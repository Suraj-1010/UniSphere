import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_dialog.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/features/academic/domain/entities/attendance_entity.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';
import 'package:unisphere/features/academic/presentation/providers/academic_providers.dart';
import 'package:unisphere/features/academic/presentation/widgets/attendance_form_sheet.dart';
import 'package:unisphere/features/academic/presentation/widgets/course_form_sheet.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';

/// Attendance Tracker view showing overall statistics, per-course breakdown,
/// and chronological attendance history.
class AttendanceTabView extends ConsumerWidget {
  const AttendanceTabView({
    required this.courses,
    required this.records,
    super.key,
  });

  final List<CourseEntity> courses;
  final List<AttendanceRecordEntity> records;

  Color _statusColor(AttendanceStatus status) {
    return switch (status) {
      AttendanceStatus.present => AppColors.success,
      AttendanceStatus.late => AppColors.warning,
      AttendanceStatus.absent => AppColors.error,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AttendanceStatistics overall = ref.watch(
      overallAttendanceStatsProvider,
    );
    final double? overallPct = overall.percentage;

    if (courses.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: UniSphereEmptyState(
            icon: Icons.how_to_reg_outlined,
            title: 'Add a course to track attendance',
            description:
                'Add your enrolled courses first, then mark Present, Late, or Absent after each lecture.',
            actionLabel: 'Add Course First',
            onAction: () => CourseFormSheet.show(context),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        96,
      ),
      children: <Widget>[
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
                        Text('Overall Attendance', style: textTheme.bodySmall),
                        const SizedBox(height: 2),
                        Text(
                          overallPct != null
                              ? '${overallPct.toStringAsFixed(1)}%'
                              : '--%',
                          style: textTheme.headlineMedium,
                        ),
                      ],
                    ),
                  ),
                  if (overall.isBelowMinimumThreshold)
                    const StatusBadge(
                      label: 'Below 75% Target',
                      color: AppColors.error,
                      icon: Icons.warning_amber_rounded,
                    )
                  else if (overallPct != null)
                    const StatusBadge(
                      label: 'On Track',
                      color: AppColors.success,
                      icon: Icons.check_circle_outline_rounded,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: overallPct != null
                      ? (overallPct / 100.0).clamp(0.0, 1.0)
                      : 0.0,
                  minHeight: 8,
                  backgroundColor: scheme.surfaceContainerHighest,
                  color: overall.isBelowMinimumThreshold
                      ? AppColors.error
                      : AppColors.success,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  _CountPill(
                    label: 'Present',
                    count: overall.presentCount,
                    color: AppColors.success,
                  ),
                  _CountPill(
                    label: 'Late',
                    count: overall.lateCount,
                    color: AppColors.warning,
                  ),
                  _CountPill(
                    label: 'Absent',
                    count: overall.absentCount,
                    color: AppColors.error,
                  ),
                  _CountPill(
                    label: 'Total',
                    count: overall.totalSessions,
                    color: AppColors.primaryIndigo,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Weighted rate: Present = 100%, Late = 50%, Absent = 0%.',
                style: textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text('Per-Course Breakdown', style: textTheme.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        UniSphereCard(
          child: Column(
            children: courses.map((CourseEntity course) {
              final AttendanceStatistics cStats = ref.watch(
                courseAttendanceStatsProvider(course.id),
              );
              final double? cPct = cStats.percentage;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            course.displayTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleSmall,
                          ),
                        ),
                        Text(
                          cPct != null
                              ? '${cPct.toStringAsFixed(0)}% (${cStats.totalSessions} sessions)'
                              : '0 sessions',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: cPct != null
                            ? (cPct / 100.0).clamp(0.0, 1.0)
                            : 0.0,
                        minHeight: 6,
                        backgroundColor: scheme.surfaceContainerHighest,
                        color: cStats.isBelowMinimumThreshold
                            ? AppColors.error
                            : course.accentColor,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text('Attendance History', style: textTheme.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        if (records.isEmpty)
          UniSphereCard(
            child: UniSphereEmptyState(
              icon: Icons.fact_check_outlined,
              title: 'No attendance sessions recorded',
              description:
                  'Log each class session to calculate course and semester attendance automatically.',
              actionLabel: 'Record Attendance',
              onAction: () => AttendanceFormSheet.show(
                context,
                courses: courses,
              ),
              compact: true,
            ),
          )
        else
          ...records.map((AttendanceRecordEntity record) {
            final Color badgeColor = _statusColor(record.status);
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: UniSphereCard(
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(record.courseName, style: textTheme.titleSmall),
                          const SizedBox(height: 2),
                          Text(record.formattedDate, style: textTheme.bodySmall),
                          if (record.note != null &&
                              record.note!.trim().isNotEmpty) ...<Widget>[
                            const SizedBox(height: 2),
                            Text(record.note!, style: textTheme.bodySmall),
                          ],
                        ],
                      ),
                    ),
                    StatusBadge(
                      label: record.status.label,
                      color: badgeColor,
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Attendance options',
                      onSelected: (String action) async {
                        if (action == 'edit') {
                          await AttendanceFormSheet.show(
                            context,
                            courses: courses,
                            existingRecord: record,
                          );
                        } else if (action == 'delete') {
                          final bool? ok = await UniSphereDialog.show(
                            context,
                            title: 'Delete attendance log?',
                            message:
                                'Remove ${record.courseName} (${record.formattedDate}) from attendance history?',
                            confirmLabel: 'Delete',
                            isDestructive: true,
                          );
                          if (ok == true) {
                            await ref
                                .read(attendanceProvider.notifier)
                                .deleteRecord(record.id);
                          }
                        }
                      },
                      itemBuilder: (_) => const <PopupMenuEntry<String>>[
                        PopupMenuItem<String>(
                          value: 'edit',
                          child: Text('Edit Log'),
                        ),
                        PopupMenuItem<String>(
                          value: 'delete',
                          child: Text('Delete Log'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text('$label: $count', style: textTheme.labelMedium),
      ],
    );
  }
}
