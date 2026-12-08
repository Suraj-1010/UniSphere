import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_constants.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/features/dashboard/domain/entities/dashboard_overview.dart';
import 'package:unisphere/features/profile/presentation/providers/user_preferences_provider.dart';

/// Displays Attendance Percentage and Daily Study Progress cards side-by-side
/// on wide screens or stacked cleanly on narrow phones.
class StudyAndAttendanceRow extends ConsumerWidget {
  const StudyAndAttendanceRow({
    required this.overview,
    super.key,
  });

  final DashboardOverview overview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final UserPreferencesState prefs = ref.watch(userPreferencesProvider);
    final bool isWide = ResponsiveLayout.isTabletOrLarger(context);

    final Widget studyCard = _StudyProgressCard(
      completedMinutes: overview.todayStudyMinutesCompleted,
      goalMinutes: prefs.dailyStudyGoalMinutes,
      onGoalTap: () => _showGoalPicker(
        context,
        ref,
        prefs.dailyStudyGoalMinutes,
      ),
    );

    final Widget attendanceCard = _AttendanceSummaryCard(
      attendancePercentage: overview.attendancePercentage,
      onTap: () => context.go(AppRoutes.academic),
    );

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(child: studyCard),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: attendanceCard),
        ],
      );
    }

    return Column(
      children: <Widget>[
        studyCard,
        const SizedBox(height: AppSpacing.sm),
        attendanceCard,
      ],
    );
  }

  Future<void> _showGoalPicker(
    BuildContext context,
    WidgetRef ref,
    int currentGoal,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        final TextTheme textTheme = Theme.of(sheetContext).textTheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.xl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Daily Study Target', style: textTheme.titleLarge),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  'Choose how much focused study time you aim for each day.',
                  style: textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: AppConstants.studyGoalPresetsMinutes.map((
                    int minutes,
                  ) {
                    final bool selected = minutes == currentGoal;
                    return ChoiceChip(
                      label: Text(
                        DateTimeFormatter.formatMinutesDuration(minutes),
                      ),
                      selected: selected,
                      onSelected: (_) {
                        ref
                            .read(userPreferencesProvider.notifier)
                            .updateDailyStudyGoal(minutes);
                        Navigator.of(sheetContext).pop();
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StudyProgressCard extends StatelessWidget {
  const _StudyProgressCard({
    required this.completedMinutes,
    required this.goalMinutes,
    required this.onGoalTap,
  });

  final int completedMinutes;
  final int goalMinutes;
  final VoidCallback onGoalTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double ratio = goalMinutes > 0
        ? (completedMinutes / goalMinutes).clamp(0.0, 1.0)
        : 0.0;

    return UniSphereCard(
      onTap: () => context.go(AppRoutes.study),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.primaryIndigo.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
                child: const Icon(
                  Icons.timer_outlined,
                  color: AppColors.primaryIndigo,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text('Daily Study Goal', style: textTheme.titleMedium),
              ),
              TextButton.icon(
                onPressed: onGoalTap,
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: Text(
                  DateTimeFormatter.formatMinutesDuration(goalMinutes),
                ),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${DateTimeFormatter.formatMinutesDuration(completedMinutes)} / ${DateTimeFormatter.formatMinutesDuration(goalMinutes)}',
            style: textTheme.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: scheme.surfaceContainerHighest,
              color: AppColors.primaryIndigo,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            completedMinutes == 0
                ? 'No Pomodoro or study sessions logged today.'
                : '${(ratio * 100).round()}% of daily target completed.',
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _AttendanceSummaryCard extends StatelessWidget {
  const _AttendanceSummaryCard({
    required this.attendancePercentage,
    required this.onTap,
  });

  final double? attendancePercentage;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double? pct = attendancePercentage;

    return UniSphereCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
                child: const Icon(
                  Icons.fact_check_outlined,
                  color: AppColors.success,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text('Overall Attendance', style: textTheme.titleMedium),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            pct != null ? '${pct.toStringAsFixed(1)}%' : '--%',
            style: textTheme.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: pct != null ? (pct / 100).clamp(0.0, 1.0) : 0.0,
              minHeight: 8,
              backgroundColor: scheme.surfaceContainerHighest,
              color: AppColors.success,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            pct != null
                ? 'Calculated across enrolled courses.'
                : 'Add courses & mark attendance to track percentages.',
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
