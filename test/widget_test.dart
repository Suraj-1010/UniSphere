import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:unisphere/app/app.dart';
import 'package:unisphere/core/services/preferences_service.dart';

Future<Widget> _createTestApp() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [
      preferencesServiceProvider.overrideWithValue(PreferencesService(prefs)),
    ],
    child: const UniSphereApp(),
  );
}

/// A phone, where the five tabs sit in the bottom bar.
void _usePhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1236, 2745);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets(
    'Renders initial Dashboard, preserves scroll state, and switches all 5 tabs',
    (WidgetTester tester) async {
      _usePhone(tester);
      await tester.pumpWidget(await _createTestApp());
      await tester.pumpAndSettle();

      // Verify Dashboard header and Quick Access above the fold
      expect(find.text('UniSphere'), findsOneWidget);
      expect(find.text('Quick Access'), findsOneWidget);

      // Scroll down to verify lazy-built Dashboard sections
      final Finder scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Daily Study Goal'),
        220,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(find.text('Daily Study Goal'), findsOneWidget);
      expect(find.text('0m / 2h'), findsOneWidget);
      expect(find.text('Overall Attendance'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Student Wallet & Expenses'),
        260,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(find.text('Student Wallet & Expenses'), findsOneWidget);
      expect(find.text(r'$0.00'), findsOneWidget);

      // Verify 5 bottom navigation destinations exist
      expect(find.byType(NavigationDestination), findsNWidgets(5));

      // Navigate across Study, Academic, Community, Profile, and back to Home
      await tester.tap(find.text('Study'));
      await tester.pumpAndSettle();
      expect(find.text('Study Hub'), findsWidgets);

      await tester.tap(find.text('Academic'));
      await tester.pumpAndSettle();
      expect(find.text('Academic Management'), findsWidgets);

      await tester.tap(find.text('Community'));
      await tester.pumpAndSettle();
      expect(find.text('Student Community'), findsWidgets);

      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Student Profile'), findsWidgets);

      // Return to Home tab and verify StatefulShellRoute preserved scroll state
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(find.text('Student Wallet & Expenses'), findsOneWidget);
    },
  );

  testWidgets(
    'Updating Settings dynamically updates Dashboard study goal and theme',
    (WidgetTester tester) async {
      _usePhone(tester);
      await tester.pumpWidget(await _createTestApp());
      await tester.pumpAndSettle();

      // Open Settings via header icon button
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Appearance'), findsOneWidget);

      // Switch to Dark theme mode
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();

      final MaterialApp app = tester.widget<MaterialApp>(
        find.byType(MaterialApp),
      );
      expect(app.themeMode, equals(ThemeMode.dark));

      // Bring '3h' chip into view and select it
      final Finder threeHourChip = find.widgetWithText(ChoiceChip, '3h');
      await tester.scrollUntilVisible(
        threeHourChip,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(threeHourChip);
      await tester.pumpAndSettle();
      await tester.tap(threeHourChip);
      await tester.pumpAndSettle();

      // Navigate back to Dashboard and verify dynamic study goal update
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('0m / 3h'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('0m / 3h'), findsOneWidget);
    },
  );

  testWidgets(
    'Quick Access tiles render overflow-free on compact phone and navigate cleanly',
    (WidgetTester tester) async {
      // Simulate compact smartphone portrait screen (375 x 812 logical px)
      tester.view.physicalSize = const Size(1125, 2436);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(await _createTestApp());
      await tester.pumpAndSettle();

      // Scroll Quick Access grid well above the bottom navigation bar
      await tester.drag(find.byType(ListView).first, const Offset(0, -380));
      await tester.pumpAndSettle();

      await tester.tap(find.text('AI Assistant'));
      await tester.pumpAndSettle();
      expect(find.text('AI Student Assistant'), findsWidgets);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Quick Access'), findsOneWidget);
    },
  );
}
