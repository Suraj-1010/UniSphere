import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/currency_formatter.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_dialog.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/core/widgets/unisphere_section_header.dart';
import 'package:unisphere/features/profile/presentation/providers/user_preferences_provider.dart';
import 'package:unisphere/features/wallet/domain/entities/wallet_entities.dart';
import 'package:unisphere/features/wallet/presentation/providers/wallet_providers.dart';
import 'package:unisphere/features/wallet/presentation/widgets/budget_form_sheet.dart';
import 'package:unisphere/features/wallet/presentation/widgets/expense_form_sheet.dart';
import 'package:unisphere/features/wallet/presentation/widgets/wallet_interactive_charts.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';

/// Module 5: Student Wallet & Private Expense Tracker screen.
class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  ExpenseCategory? _categoryFilter;

  @override
  Widget build(BuildContext context) {
    final UserPreferencesState prefs = ref.watch(userPreferencesProvider);
    final String currencyCode = prefs.currencyCode;
    final bool isCloudBacked = ref.watch(walletRepositoryProvider).isCloudBacked;
    final List<ExpenseEntity> expenses =
        ref.watch(expensesProvider).value ?? const <ExpenseEntity>[];
    final MonthlyBudgetEntity? budget = ref
        .watch(currentMonthlyBudgetProvider)
        .value;
    final WalletReportPeriod activePeriod = ref.watch(
      walletReportPeriodProvider,
    );
    final WalletReportSummary report = ref.watch(walletReportSummaryProvider);
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    final List<ExpenseEntity> filteredExpenses = _categoryFilter == null
        ? expenses
        : expenses
              .where((ExpenseEntity e) => e.category == _categoryFilter)
              .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Student Wallet'),
        actions: <Widget>[
          TextButton.icon(
            onPressed: () => context.push(AppRoutes.settings),
            icon: const Icon(Icons.currency_exchange_rounded, size: 16),
            label: Text(currencyCode),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: ResponsiveLayout.maxContentWidth,
            ),
            child: ListView(
              padding: ResponsiveLayout.horizontalPagePadding(context).add(
                const EdgeInsets.only(
                  top: AppSpacing.md,
                  bottom: 96,
                ),
              ),
              children: <Widget>[
                if (report.budgetHealth == BudgetHealthStatus.exceeded ||
                    report.budgetHealth ==
                        BudgetHealthStatus.approachingLimit) ...<Widget>[
                  _BudgetAlertBanner(
                    report: report,
                    currencyCode: currencyCode,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                UniSphereCard(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xxs,
                        children: <Widget>[
                          StatusBadge(
                            label: isCloudBacked
                                ? 'Private RLS Sync'
                                : 'Private Local Storage',
                            color: isCloudBacked
                                ? AppColors.success
                                : AppColors.info,
                            icon: Icons.lock_outline_rounded,
                          ),
                          StatusBadge(
                            label: currencyCode,
                            color: AppColors.primaryBlue,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'This Month Spent',
                                  style: textTheme.bodySmall,
                                ),
                                Text(
                                  CurrencyFormatter.format(
                                    report.monthTotal,
                                    currencyCode: currencyCode,
                                  ),
                                  style: textTheme.displaySmall,
                                ),
                              ],
                            ),
                          ),
                          UniSphereButton(
                            label: budget == null
                                ? 'Set Budget'
                                : 'Edit Budget',
                            icon: Icons.savings_outlined,
                            variant: UniSphereButtonVariant.secondary,
                            onPressed: () => BudgetFormSheet.show(
                              context,
                              currencyCode: currencyCode,
                              existingBudget: budget,
                            ),
                          ),
                        ],
                      ),
                      if (budget != null) ...<Widget>[
                        const SizedBox(height: AppSpacing.sm),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: ((report.budgetUsagePercent ?? 0) / 100.0)
                                .clamp(0.0, 1.0),
                            minHeight: 8,
                            backgroundColor: scheme.surfaceContainerHighest,
                            color: switch (report.budgetHealth) {
                              BudgetHealthStatus.exceeded => AppColors.error,
                              BudgetHealthStatus.approachingLimit =>
                                AppColors.warning,
                              _ => AppColors.success,
                            },
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Monthly budget: ${CurrencyFormatter.format(budget.limitAmount, currencyCode: currencyCode)} (${(report.budgetUsagePercent ?? 0).toStringAsFixed(0)}% used)',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                const UniSphereSectionHeader(
                  title: 'Spending Reports & Interactive Charts',
                  subtitle: 'Switch between Daily, Weekly, and Monthly views',
                ),
                const SizedBox(height: AppSpacing.sm),
                SegmentedButton<WalletReportPeriod>(
                  segments: const <ButtonSegment<WalletReportPeriod>>[
                    ButtonSegment<WalletReportPeriod>(
                      value: WalletReportPeriod.daily,
                      label: Text('Daily'),
                    ),
                    ButtonSegment<WalletReportPeriod>(
                      value: WalletReportPeriod.weekly,
                      label: Text('Weekly'),
                    ),
                    ButtonSegment<WalletReportPeriod>(
                      value: WalletReportPeriod.monthly,
                      label: Text('Monthly'),
                    ),
                  ],
                  selected: <WalletReportPeriod>{activePeriod},
                  onSelectionChanged: (Set<WalletReportPeriod> selection) {
                    ref
                        .read(walletReportPeriodProvider.notifier)
                        .selectPeriod(selection.first);
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                UniSphereCard(
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Selected Period Total',
                              style: textTheme.bodySmall,
                            ),
                            Text(
                              CurrencyFormatter.format(
                                report.periodTotal,
                                currencyCode: currencyCode,
                              ),
                              style: textTheme.headlineSmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      StatusBadge(
                        label: '${report.periodTransactionCount} Transactions',
                        color: AppColors.primaryIndigo,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                WalletInteractiveCharts(
                  report: report,
                  currencyCode: currencyCode,
                ),
                const SizedBox(height: AppSpacing.lg),
                UniSphereSectionHeader(
                  title: 'Spending History (${filteredExpenses.length})',
                  actionLabel: 'Add Expense',
                  onAction: () => ExpenseFormSheet.show(
                    context,
                    currencyCode: currencyCode,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: <Widget>[
                      ChoiceChip(
                        label: const Text('All'),
                        selected: _categoryFilter == null,
                        onSelected: (_) =>
                            setState(() => _categoryFilter = null),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      ...ExpenseCategory.values.map((ExpenseCategory cat) {
                        return Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.xs),
                          child: ChoiceChip(
                            label: Text(cat.label),
                            selected: _categoryFilter == cat,
                            onSelected: (_) => setState(
                              () => _categoryFilter = _categoryFilter == cat
                                  ? null
                                  : cat,
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (filteredExpenses.isEmpty)
                  UniSphereCard(
                    child: UniSphereEmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: expenses.isEmpty
                          ? 'No expenses recorded yet'
                          : 'No expenses in this category',
                      description:
                          'Log meals, bus passes, rent, textbooks, and shopping privately.',
                      actionLabel: 'Log First Expense',
                      onAction: () => ExpenseFormSheet.show(
                        context,
                        currencyCode: currencyCode,
                      ),
                      compact: true,
                    ),
                  )
                else
                  ...filteredExpenses.map((ExpenseEntity expense) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: UniSphereCard(
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: expense.category.color.withValues(
                                  alpha: 0.14,
                                ),
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusSm,
                                ),
                              ),
                              child: Icon(
                                expense.category.icon,
                                color: expense.category.color,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    expense.title,
                                    style: textTheme.titleSmall,
                                  ),
                                  Text(
                                    '${expense.category.label} • ${DateTimeFormatter.formatShortDateTime(expense.expenseDate)}',
                                    style: textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: <Widget>[
                                Text(
                                  CurrencyFormatter.format(
                                    expense.amount,
                                    currencyCode: currencyCode,
                                  ),
                                  style: textTheme.titleSmall,
                                ),
                                Text(
                                  expense.isSynced ? 'Synced' : 'Local',
                                  style: textTheme.bodySmall?.copyWith(
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                            PopupMenuButton<String>(
                              tooltip: 'Expense options',
                              onSelected: (String action) async {
                                if (action == 'edit') {
                                  await ExpenseFormSheet.show(
                                    context,
                                    currencyCode: currencyCode,
                                    existingExpense: expense,
                                  );
                                } else if (action == 'delete') {
                                  final bool? ok = await UniSphereDialog.show(
                                    context,
                                    title: 'Delete "${expense.title}"?',
                                    message:
                                        'Remove this expense from your spending history?',
                                    confirmLabel: 'Delete',
                                    isDestructive: true,
                                  );
                                  if (ok == true) {
                                    await ref
                                        .read(expensesProvider.notifier)
                                        .deleteExpense(expense.id);
                                  }
                                }
                              },
                              itemBuilder: (_) =>
                                  const <PopupMenuEntry<String>>[
                                    PopupMenuItem<String>(
                                      value: 'edit',
                                      child: Text('Edit Expense'),
                                    ),
                                    PopupMenuItem<String>(
                                      value: 'delete',
                                      child: Text('Delete Expense'),
                                    ),
                                  ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => ExpenseFormSheet.show(
          context,
          currencyCode: currencyCode,
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Expense'),
      ),
    );
  }
}

class _BudgetAlertBanner extends StatelessWidget {
  const _BudgetAlertBanner({
    required this.report,
    required this.currencyCode,
  });

  final WalletReportSummary report;
  final String currencyCode;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool exceeded = report.budgetHealth == BudgetHealthStatus.exceeded;
    final Color accent = exceeded ? AppColors.error : AppColors.warning;
    final double limit = report.monthBudget?.limitAmount ?? 0;
    final double overBy = (report.monthTotal - limit).clamp(0, double.infinity);

    return UniSphereCard(
      borderColor: accent.withValues(alpha: 0.5),
      backgroundColor: accent.withValues(alpha: 0.08),
      child: Row(
        children: <Widget>[
          Icon(Icons.warning_amber_rounded, color: accent),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  exceeded
                      ? 'Monthly Budget Exceeded'
                      : 'Approaching Monthly Budget Limit',
                  style: textTheme.titleSmall?.copyWith(color: accent),
                ),
                Text(
                  exceeded
                      ? 'You are ${CurrencyFormatter.format(overBy, currencyCode: currencyCode)} over your ${CurrencyFormatter.format(limit, currencyCode: currencyCode)} monthly budget.'
                      : 'You have used ${(report.budgetUsagePercent ?? 0).toStringAsFixed(0)}% of your ${CurrencyFormatter.format(limit, currencyCode: currencyCode)} monthly budget.',
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
