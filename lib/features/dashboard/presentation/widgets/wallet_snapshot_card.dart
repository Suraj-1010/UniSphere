import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/currency_formatter.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/core/widgets/unisphere_section_header.dart';
import 'package:unisphere/features/dashboard/domain/entities/dashboard_overview.dart';
import 'package:unisphere/features/profile/presentation/providers/user_preferences_provider.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';

/// Displays recent expenses and current monthly spend formatted in the user's
/// preferred currency.
class WalletSnapshotCard extends ConsumerWidget {
  const WalletSnapshotCard({
    required this.overview,
    super.key,
  });

  final DashboardOverview overview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final UserPreferencesState prefs = ref.watch(userPreferencesProvider);
    final TextTheme textTheme = Theme.of(context).textTheme;

    final String formattedSpent = CurrencyFormatter.format(
      overview.monthlySpentTotal,
      currencyCode: prefs.currencyCode,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        UniSphereSectionHeader(
          title: 'Student Wallet & Expenses',
          subtitle: 'Private personal spending overview',
          actionLabel: 'Open Wallet',
          onAction: () => context.push(AppRoutes.wallet),
        ),
        const SizedBox(height: AppSpacing.sm),
        UniSphereCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('This Month Spent', style: textTheme.bodySmall),
                        const SizedBox(height: 2),
                        Text(formattedSpent, style: textTheme.headlineMedium),
                      ],
                    ),
                  ),
                  StatusBadge(
                    label: overview.monthlyBudgetLimit != null &&
                            overview.monthlySpentTotal >=
                                overview.monthlyBudgetLimit!
                        ? '${prefs.currencyCode} • Over Budget'
                        : prefs.currencyCode,
                    color: overview.monthlyBudgetLimit != null &&
                            overview.monthlySpentTotal >=
                                overview.monthlyBudgetLimit!
                        ? AppColors.error
                        : AppColors.primaryBlue,
                    icon: Icons.payments_outlined,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              const Divider(),
              if (overview.recentExpenses.isEmpty)
                UniSphereEmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'No expenses logged yet',
                  description:
                      'Track food, transport, textbooks, and monthly budgets privately in Student Wallet.',
                  actionLabel: 'Change Currency (${prefs.currencyCode})',
                  onAction: () => context.push(AppRoutes.settings),
                  compact: true,
                )
              else
                ...overview.recentExpenses.map((ExpenseSummaryItem expense) {
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(expense.title, style: textTheme.titleSmall),
                    subtitle: Text(
                      expense.category,
                      style: textTheme.bodySmall,
                    ),
                    trailing: Text(
                      CurrencyFormatter.format(
                        expense.amount,
                        currencyCode: prefs.currencyCode,
                      ),
                      style: textTheme.titleSmall,
                    ),
                  );
                }),
            ],
          ),
        ),
      ],
    );
  }
}
