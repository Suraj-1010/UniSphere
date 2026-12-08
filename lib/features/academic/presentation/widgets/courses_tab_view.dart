import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_dialog.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/features/academic/domain/entities/attendance_entity.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';
import 'package:unisphere/features/academic/presentation/providers/academic_providers.dart';
import 'package:unisphere/features/academic/presentation/widgets/course_form_sheet.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';

/// Displays enrolled courses, total credit load, and quick edit/delete actions.
class CoursesTabView extends ConsumerWidget {
  const CoursesTabView({
    required this.courses,
    super.key,
  });

  final List<CourseEntity> courses;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    if (courses.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: UniSphereEmptyState(
            icon: Icons.menu_book_rounded,
            title: 'No courses enrolled yet',
            description:
                'Add your semester courses first to organize your weekly class schedule, assignments, and attendance.',
            actionLabel: 'Add First Course',
            onAction: () => CourseFormSheet.show(context),
          ),
        ),
      );
    }

    final double totalCredits = courses.fold<double>(
      0,
      (double sum, CourseEntity c) => sum + c.credits,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        96,
      ),
      children: <Widget>[
        UniSphereCard(
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Enrolled Courses', style: textTheme.bodySmall),
                    const SizedBox(height: 2),
                    Text(
                      '${courses.length} ${courses.length == 1 ? 'Course' : 'Courses'} • ${totalCredits.toStringAsFixed(1)} Credits',
                      style: textTheme.titleLarge,
                    ),
                  ],
                ),
              ),
              StatusBadge(
                label: courses.first.isSynced ? 'Synced' : 'Local Only',
                color: courses.first.isSynced
                    ? AppColors.success
                    : AppColors.info,
                icon: courses.first.isSynced
                    ? Icons.cloud_done_outlined
                    : Icons.smartphone_rounded,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        ...courses.map((CourseEntity course) {
          final AttendanceStatistics stats = ref.watch(
            courseAttendanceStatsProvider(course.id),
          );
          final double? pct = stats.percentage;

          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: UniSphereCard(
              onTap: () => context.push(AppRoutes.courseDetailPath(course.id)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        width: 12,
                        height: 44,
                        decoration: BoxDecoration(
                          color: course.accentColor,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              course.displayTitle,
                              style: textTheme.titleMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${course.professorName} • ${course.credits.toStringAsFixed(1)} credits',
                              style: textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Course options',
                        onSelected: (String action) async {
                          if (action == 'edit') {
                            await CourseFormSheet.show(
                              context,
                              existingCourse: course,
                            );
                          } else if (action == 'delete') {
                            final bool? confirmed = await UniSphereDialog.show(
                              context,
                              title: 'Delete "${course.name}"?',
                              message:
                                  'Deleting a course also removes its scheduled classes, assignments, and attendance logs.',
                              confirmLabel: 'Delete',
                              isDestructive: true,
                              icon: Icons.delete_outline_rounded,
                            );
                            if (confirmed == true) {
                              await ref
                                  .read(coursesProvider.notifier)
                                  .deleteCourse(course.id);
                            }
                          }
                        },
                        itemBuilder: (BuildContext context) =>
                            const <PopupMenuEntry<String>>[
                              PopupMenuItem<String>(
                                value: 'edit',
                                child: Text('Edit Course'),
                              ),
                              PopupMenuItem<String>(
                                value: 'delete',
                                child: Text('Delete Course'),
                              ),
                            ],
                      ),
                    ],
                  ),
                  if (course.description != null &&
                      course.description!.trim().isNotEmpty) ...<Widget>[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      course.description!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xxs,
                    children: <Widget>[
                      StatusBadge(
                        label: pct != null
                            ? 'Attendance: ${pct.toStringAsFixed(0)}%'
                            : 'No attendance yet',
                        color: stats.isBelowMinimumThreshold
                            ? AppColors.error
                            : AppColors.primaryIndigo,
                        icon: Icons.how_to_reg_outlined,
                      ),
                      const StatusBadge(
                        label: 'View Details & Notes',
                        color: AppColors.primaryBlue,
                        icon: Icons.arrow_forward_rounded,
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
