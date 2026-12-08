import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/core/widgets/unisphere_section_header.dart';
import 'package:unisphere/features/dashboard/domain/entities/dashboard_overview.dart';

/// Displays today's scheduled classes or a clean empty state.
class TodayScheduleCard extends StatelessWidget {
  const TodayScheduleCard({
    required this.classes,
    super.key,
  });

  final List<ScheduledClassSummary> classes;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        UniSphereSectionHeader(
          title: "Today's Classes",
          subtitle: 'Your daily academic timetable',
          actionLabel: 'Timetable',
          onAction: () => context.go(AppRoutes.academic),
        ),
        const SizedBox(height: AppSpacing.sm),
        UniSphereCard(
          child: classes.isEmpty
              ? UniSphereEmptyState(
                  icon: Icons.calendar_today_rounded,
                  title: 'No classes scheduled today',
                  description:
                      'Once you add your weekly class timetable in Academic Management, upcoming lectures appear here.',
                  actionLabel: 'Open Academic Hub',
                  onAction: () => context.go(AppRoutes.academic),
                  compact: true,
                )
              : Column(
                  children: classes.map((ScheduledClassSummary item) {
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.schedule_rounded,
                        color: scheme.primary,
                      ),
                      title: Text(item.courseName, style: textTheme.titleSmall),
                      subtitle: Text(
                        '${item.classroom} • ${item.professorName}',
                        style: textTheme.bodySmall,
                      ),
                      trailing: Text(
                        '${item.startTimeLabel} - ${item.endTimeLabel}',
                        style: textTheme.labelMedium,
                      ),
                    );
                  }).toList(),
                ),
        ),
      ],
    );
  }
}
