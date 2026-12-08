import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_error_state.dart';
import 'package:unisphere/core/widgets/unisphere_section_header.dart';
import 'package:unisphere/features/academic/domain/entities/assignment_entity.dart';
import 'package:unisphere/features/academic/domain/entities/attendance_entity.dart';
import 'package:unisphere/features/academic/domain/entities/class_schedule_entity.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';
import 'package:unisphere/features/academic/presentation/providers/academic_providers.dart';
import 'package:unisphere/features/academic/presentation/widgets/assignment_form_sheet.dart';
import 'package:unisphere/features/academic/presentation/widgets/attendance_form_sheet.dart';
import 'package:unisphere/features/academic/presentation/widgets/course_form_sheet.dart';
import 'package:unisphere/features/academic/presentation/widgets/schedule_form_sheet.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';
import 'package:unisphere/features/study/presentation/providers/study_providers.dart';
import 'package:unisphere/features/study/presentation/widgets/note_editor_sheet.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';

/// Detailed view for a single [CourseEntity], showing professor details,
/// credits, scheduled slots, course-specific assignments, attendance stats,
/// and the course notes link.
class CourseDetailScreen extends ConsumerWidget {
  const CourseDetailScreen({
    required this.courseId,
    super.key,
  });

  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<CourseEntity> courses =
        ref.watch(coursesProvider).value ?? const <CourseEntity>[];
    CourseEntity? course;
    for (final CourseEntity item in courses) {
      if (item.id == courseId) {
        course = item;
        break;
      }
    }

    if (course == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Course Details')),
        body: UniSphereErrorState(
          title: 'Course not found',
          message: 'This course may have been removed.',
          onRetry: () => context.go(AppRoutes.academic),
        ),
      );
    }

    final CourseEntity activeCourse = course;
    final List<ClassScheduleEntity> courseSchedules =
        (ref.watch(schedulesProvider).value ?? const <ClassScheduleEntity>[])
            .where((ClassScheduleEntity s) => s.courseId == activeCourse.id)
            .toList();
    final List<AssignmentEntity> courseAssignments =
        (ref.watch(assignmentsProvider).value ?? const <AssignmentEntity>[])
            .where((AssignmentEntity a) => a.courseId == activeCourse.id)
            .toList();
    final AttendanceStatistics stats = ref.watch(
      courseAttendanceStatsProvider(activeCourse.id),
    );
    final List<StudyNoteEntity> courseNotes =
        (ref.watch(studyNotesProvider).value ?? const <StudyNoteEntity>[])
            .where((StudyNoteEntity n) => n.courseId == activeCourse.id)
            .toList();
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(activeCourse.displayTitle),
        actions: <Widget>[
          IconButton(
            tooltip: 'Edit Course',
            onPressed: () =>
                CourseFormSheet.show(context, existingCourse: activeCourse),
            icon: const Icon(Icons.edit_outlined),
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
                  bottom: AppSpacing.xxl,
                ),
              ),
              children: <Widget>[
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
                            label:
                                '${activeCourse.credits.toStringAsFixed(1)} Credits',
                            color: activeCourse.accentColor,
                            icon: Icons.stars_rounded,
                          ),
                          StatusBadge(
                            label: stats.percentage != null
                                ? 'Attendance: ${stats.percentage!.toStringAsFixed(1)}%'
                                : 'Attendance: --%',
                            color: stats.isBelowMinimumThreshold
                                ? AppColors.error
                                : AppColors.success,
                            icon: Icons.how_to_reg_outlined,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        activeCourse.displayTitle,
                        style: textTheme.headlineSmall,
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        activeCourse.professorEmail != null
                            ? 'Instructor: ${activeCourse.professorName} (${activeCourse.professorEmail})'
                            : 'Instructor: ${activeCourse.professorName}',
                        style: textTheme.bodyMedium,
                      ),
                      if (activeCourse.description != null &&
                          activeCourse.description!.trim().isNotEmpty) ...<
                        Widget
                      >[
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          activeCourse.description!,
                          style: textTheme.bodyMedium,
                        ),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: <Widget>[
                          UniSphereButton(
                            label: 'Mark Attendance',
                            icon: Icons.fact_check_outlined,
                            variant: UniSphereButtonVariant.secondary,
                            onPressed: () => AttendanceFormSheet.show(
                              context,
                              courses: courses,
                              preselectedCourseId: activeCourse.id,
                            ),
                          ),
                          UniSphereButton(
                            label: 'Add Class Slot',
                            icon: Icons.schedule_rounded,
                            variant: UniSphereButtonVariant.outlined,
                            onPressed: () => ScheduleFormSheet.show(
                              context,
                              courses: courses,
                              preselectedCourseId: activeCourse.id,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                UniSphereSectionHeader(
                  title: 'Weekly Class Slots (${courseSchedules.length})',
                  actionLabel: 'Add Slot',
                  onAction: () => ScheduleFormSheet.show(
                    context,
                    courses: courses,
                    preselectedCourseId: activeCourse.id,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                UniSphereCard(
                  child: courseSchedules.isEmpty
                      ? Text(
                          'No lecture or lab times added for this course yet.',
                          style: textTheme.bodyMedium,
                        )
                      : Column(
                          children: courseSchedules.map((
                            ClassScheduleEntity s,
                          ) {
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                '${s.dayName} • ${s.formattedTimeRange}',
                                style: textTheme.titleSmall,
                              ),
                              subtitle: Text(
                                s.classroom,
                                style: textTheme.bodySmall,
                              ),
                            );
                          }).toList(),
                        ),
                ),
                const SizedBox(height: AppSpacing.lg),
                UniSphereSectionHeader(
                  title: 'Course Assignments (${courseAssignments.length})',
                  actionLabel: 'Add Deadline',
                  onAction: () => AssignmentFormSheet.show(
                    context,
                    courses: courses,
                    preselectedCourseId: activeCourse.id,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                UniSphereCard(
                  child: courseAssignments.isEmpty
                      ? Text(
                          'No assignments or exams created for this course yet.',
                          style: textTheme.bodyMedium,
                        )
                      : Column(
                          children: courseAssignments.map((AssignmentEntity a) {
                            return CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              value: a.isCompleted,
                              onChanged: (_) => ref
                                  .read(assignmentsProvider.notifier)
                                  .toggleCompleted(a),
                              title: Text(
                                a.title,
                                style: textTheme.titleSmall?.copyWith(
                                  decoration: a.isCompleted
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              subtitle: Text(
                                'Due ${DateTimeFormatter.formatShortDateTime(a.dueDate)}',
                                style: textTheme.bodySmall,
                              ),
                            );
                          }).toList(),
                        ),
                ),
                const SizedBox(height: AppSpacing.lg),
                UniSphereSectionHeader(
                  title: 'Course Notes (${courseNotes.length})',
                  actionLabel: 'Add Note',
                  onAction: () => NoteEditorSheet.show(
                    context,
                    courses: courses,
                    preselectedCourse: activeCourse,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                UniSphereCard(
                  child: courseNotes.isEmpty
                      ? Text(
                          'No notes linked to "${activeCourse.name}" yet. Tap "Add Note" to create one.',
                          style: textTheme.bodyMedium,
                        )
                      : Column(
                          children: courseNotes.map((StudyNoteEntity note) {
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(
                                Icons.edit_note_rounded,
                                color: AppColors.primaryIndigo,
                              ),
                              title: Text(
                                note.title,
                                style: textTheme.titleSmall,
                              ),
                              subtitle: Text(
                                note.content,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall,
                              ),
                              onTap: () => NoteEditorSheet.show(
                                context,
                                courses: courses,
                                existingNote: note,
                              ),
                            );
                          }).toList(),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
