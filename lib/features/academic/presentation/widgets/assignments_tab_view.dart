import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_dialog.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/features/academic/domain/entities/assignment_entity.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';
import 'package:unisphere/features/academic/presentation/providers/academic_providers.dart';
import 'package:unisphere/features/academic/presentation/widgets/assignment_form_sheet.dart';
import 'package:unisphere/features/academic/presentation/widgets/course_form_sheet.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';

enum _AssignmentStatusFilter { pending, completed, all }

/// Assignment Manager view sorted by nearest deadline with pending/completed
/// filtering and one-tap completion toggles.
class AssignmentsTabView extends ConsumerStatefulWidget {
  const AssignmentsTabView({
    required this.courses,
    required this.assignments,
    super.key,
  });

  final List<CourseEntity> courses;
  final List<AssignmentEntity> assignments;

  @override
  ConsumerState<AssignmentsTabView> createState() => _AssignmentsTabViewState();
}

class _AssignmentsTabViewState extends ConsumerState<AssignmentsTabView> {
  _AssignmentStatusFilter _filter = _AssignmentStatusFilter.pending;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final DateTime now = DateTime.now();

    if (widget.courses.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: UniSphereEmptyState(
            icon: Icons.assignment_outlined,
            title: 'Add a course to manage assignments',
            description:
                'Enroll your courses first so every assignment and exam deadline links cleanly to its subject.',
            actionLabel: 'Add Course First',
            onAction: () => CourseFormSheet.show(context),
          ),
        ),
      );
    }

    final int pendingCount = widget.assignments
        .where((AssignmentEntity a) => !a.isCompleted)
        .length;
    final int completedCount = widget.assignments.length - pendingCount;

    final List<AssignmentEntity> filtered = switch (_filter) {
      _AssignmentStatusFilter.pending =>
        widget.assignments.where((AssignmentEntity a) => !a.isCompleted).toList(),
      _AssignmentStatusFilter.completed =>
        widget.assignments.where((AssignmentEntity a) => a.isCompleted).toList(),
      _AssignmentStatusFilter.all => widget.assignments,
    };

    return Column(
      children: <Widget>[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Row(
            children: <Widget>[
              ChoiceChip(
                label: Text('Pending ($pendingCount)'),
                selected: _filter == _AssignmentStatusFilter.pending,
                onSelected: (_) =>
                    setState(() => _filter = _AssignmentStatusFilter.pending),
              ),
              const SizedBox(width: AppSpacing.xs),
              ChoiceChip(
                label: Text('Completed ($completedCount)'),
                selected: _filter == _AssignmentStatusFilter.completed,
                onSelected: (_) =>
                    setState(() => _filter = _AssignmentStatusFilter.completed),
              ),
              const SizedBox(width: AppSpacing.xs),
              ChoiceChip(
                label: Text('All (${widget.assignments.length})'),
                selected: _filter == _AssignmentStatusFilter.all,
                onSelected: (_) =>
                    setState(() => _filter = _AssignmentStatusFilter.all),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: UniSphereEmptyState(
                      icon: Icons.task_alt_rounded,
                      title: _filter == _AssignmentStatusFilter.completed
                          ? 'No completed assignments yet'
                          : 'No pending assignments',
                      description:
                          'Add homework deadlines, projects, and exam dates sorted automatically by due date.',
                      actionLabel: 'Create Assignment',
                      onAction: () => AssignmentFormSheet.show(
                        context,
                        courses: widget.courses,
                      ),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    96,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (BuildContext context, int index) {
                    final AssignmentEntity item = filtered[index];
                    final bool overdue = item.isOverdueAt(now);

                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: UniSphereCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Checkbox(
                                  value: item.isCompleted,
                                  onChanged: (_) {
                                    ref
                                        .read(assignmentsProvider.notifier)
                                        .toggleCompleted(item);
                                  },
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        item.title,
                                        style: textTheme.titleMedium?.copyWith(
                                          decoration: item.isCompleted
                                              ? TextDecoration.lineThrough
                                              : null,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${item.courseName} • Due ${DateTimeFormatter.formatShortDateTime(item.dueDate)}',
                                        style: textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  tooltip: 'Assignment options',
                                  onSelected: (String action) async {
                                    if (action == 'edit') {
                                      await AssignmentFormSheet.show(
                                        context,
                                        courses: widget.courses,
                                        existingAssignment: item,
                                      );
                                    } else if (action == 'delete') {
                                      final bool? ok =
                                          await UniSphereDialog.show(
                                            context,
                                            title: 'Delete "${item.title}"?',
                                            message:
                                                'This removes the deadline from your Academic Manager.',
                                            confirmLabel: 'Delete',
                                            isDestructive: true,
                                          );
                                      if (ok == true) {
                                        await ref
                                            .read(assignmentsProvider.notifier)
                                            .deleteAssignment(item.id);
                                      }
                                    }
                                  },
                                  itemBuilder: (_) =>
                                      const <PopupMenuEntry<String>>[
                                        PopupMenuItem<String>(
                                          value: 'edit',
                                          child: Text('Edit Deadline'),
                                        ),
                                        PopupMenuItem<String>(
                                          value: 'delete',
                                          child: Text('Delete Deadline'),
                                        ),
                                      ],
                                ),
                              ],
                            ),
                            if (item.description != null &&
                                item.description!.trim().isNotEmpty) ...<
                              Widget
                            >[
                              Padding(
                                padding: const EdgeInsets.only(
                                  left: AppSpacing.xl,
                                  bottom: AppSpacing.xs,
                                ),
                                child: Text(
                                  item.description!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodySmall,
                                ),
                              ),
                            ],
                            Padding(
                              padding: const EdgeInsets.only(
                                left: AppSpacing.xl,
                              ),
                              child: Wrap(
                                spacing: AppSpacing.xs,
                                runSpacing: AppSpacing.xxs,
                                children: <Widget>[
                                  StatusBadge(
                                    label: item.isExam
                                        ? 'Examination'
                                        : 'Assignment',
                                    color: item.isExam
                                        ? AppColors.warning
                                        : AppColors.primaryBlue,
                                  ),
                                  if (overdue)
                                    const StatusBadge(
                                      label: 'Overdue',
                                      color: AppColors.error,
                                      icon: Icons.warning_amber_rounded,
                                    )
                                  else if (item.isCompleted)
                                    const StatusBadge(
                                      label: 'Completed',
                                      color: AppColors.success,
                                      icon: Icons.check_circle_outline_rounded,
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
