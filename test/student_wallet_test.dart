import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:unisphere/app/app.dart';
import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/features/wallet/data/wallet_repository_impl.dart';
import 'package:unisphere/features/wallet/domain/entities/wallet_entities.dart';

void main() {
  group('Wallet Domain & LocalWalletRepository', () {
    test(
      'computes daily/weekly/monthly reports, category totals, and budget alerts',
      () async {
        final DateTime refNow = DateTime(2026, 12, 10, 14, 0);
        final List<ExpenseEntity> sample = <ExpenseEntity>[
          ExpenseEntity(
            id: 'e1',
            userId: 'local',
            title: 'Lunch',
            category: ExpenseCategory.food,
            amount: 15.0,
            expenseDate: DateTime(2026, 12, 10, 12, 0),
          ),
          ExpenseEntity(
            id: 'e2',
            userId: 'local',
            title: 'Metro Pass',
            category: ExpenseCategory.transportation,
            amount: 70.0,
            expenseDate: DateTime(2026, 12, 8, 9, 0),
          ),
          ExpenseEntity(
            id: 'e3',
            userId: 'local',
            title: 'Lab Manual',
            category: ExpenseCategory.tuitionEducation,
            amount: 100.0,
            expenseDate: DateTime(2026, 12, 1, 16, 0),
          ),
        ];

        const MonthlyBudgetEntity budget = MonthlyBudgetEntity(
          id: 'b1',
          userId: 'local',
          yearMonth: '2026-12',
          limitAmount: 200.0,
          alertThresholdPercent: 80,
        );

        final WalletReportSummary monthly = WalletReportSummary.compute(
          expenses: sample,
          activePeriod: WalletReportPeriod.monthly,
          activeMonthBudget: budget,
          referenceNow: refNow,
        );

        expect(monthly.todayTotal, closeTo(15.0, 0.01));
        expect(monthly.weekTotal, closeTo(85.0, 0.01));
        expect(monthly.monthTotal, closeTo(185.0, 0.01));
        // 185 / 200 = 92.5% -> approachingLimit (>= 80% and < 100%)
        expect(
          monthly.budgetHealth,
          equals(BudgetHealthStatus.approachingLimit),
        );
        expect(
          monthly.categoryTotalsForPeriod[ExpenseCategory.food],
          closeTo(15.0, 0.01),
        );

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        final LocalWalletRepository repo = LocalWalletRepository(prefs);

        expect(
          () => repo.saveExpense(
            ExpenseEntity(
              id: 'bad',
              userId: 'local',
              title: 'Zero',
              category: ExpenseCategory.other,
              amount: 0,
              expenseDate: refNow,
            ),
          ),
          throwsA(isA<AppException>()),
        );
      },
    );
  });

  testWidgets(
    'Adding expenses and monthly budget triggers budget alert and syncs to Home Dashboard',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1236, 2745);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesServiceProvider.overrideWithValue(
              PreferencesService(prefs),
            ),
          ],
          child: const UniSphereApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Open Student Wallet from Quick Access on Home Dashboard
      await tester.tap(find.text('Student Wallet'));
      await tester.pumpAndSettle();

      // 1. Set Monthly Budget to $100
      await tester.tap(find.widgetWithText(UniSphereButton, 'Set Budget'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, '100');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      await tester.tap(
        find.widgetWithText(UniSphereButton, 'Save Monthly Budget'),
      );
      await tester.pumpAndSettle();

      // 2. Add an Expense of $125 (exceeding the $100 budget)
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      final Finder expenseFields = find.byType(TextFormField);
      await tester.enterText(expenseFields.at(0), 'Calculus Textbook');
      await tester.enterText(expenseFields.at(1), '125.00');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(UniSphereButton, 'Save Expense'));
      await tester.pumpAndSettle();

      // Verify Budget Exceeded alert and formatted currency total
      expect(find.text('Monthly Budget Exceeded'), findsOneWidget);
      expect(find.text(r'$125.00'), findsWidgets);

      // 3. Return to Home Dashboard and verify live Wallet Snapshot sync
      await tester.pageBack();
      await tester.pumpAndSettle();

      final Finder dashboardScroll = find.descendant(
        of: find.byType(RefreshIndicator),
        matching: find.byType(Scrollable),
      ).first;
      await tester.scrollUntilVisible(
        find.text('Calculus Textbook'),
        240,
        scrollable: dashboardScroll,
      );
      await tester.pumpAndSettle();

      expect(find.text('Calculus Textbook'), findsOneWidget);
      expect(find.text('USD • Over Budget'), findsOneWidget);
    },
  );
}
