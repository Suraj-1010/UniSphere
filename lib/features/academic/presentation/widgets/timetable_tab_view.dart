import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_dialog.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/features/academic/domain/entities/class_schedule_entity.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';
import 'package:unisphere/features/academic/presentation/providers/academic_providers.dart';
import 'package:unisphere/features/academic/presentation/widgets/course_form_sheet.dart';
import 'package:unisphere/features/academic/presentation/widgets/schedule_form_sheet.dart';

/// Weekly timetable view supporting full-week grouping or single-day filtering.
class TimetableTabView extends ConsumerStatefulWidget {
  const TimetableTabView({
    required this.courses,
    required this.schedules,
    super.key,
  });

  final List<CourseEntity> courses;
  final List<ClassScheduleEntity> schedules;

  @override
  ConsumerState<TimetableTabView> createState() => _TimetableTabViewState();
}

class _TimetableTabViewState extends ConsumerState<TimetableTabView> {
  /// `0` means "All Week"; `1..7` means Monday..Sunday.
  int _selectedDayFilter = 0;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    if (widget.courses.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: UniSphereEmptyState(
            icon: Icons.calendar_view_week_rounded,
            title: 'Add a course to build your timetable',
            description:
                'Create at least one course first, then add weekly lecture and lab time slots.',
            actionLabel: 'Add Course First',
            onAction: () => CourseFormSheet.show(context),
          ),
        ),
      );
    }

    final List<ClassScheduleEntity> visible = _selectedDayFilter == 0
        ? widget.schedules
        : widget.schedules
              .where(
                (ClassScheduleEntity s) => s.dayOfWeek == _selectedDayFilter,
              )
              .toList();

    final Map<String, CourseEntity> courseMap = <String, CourseEntity>{
      for (final CourseEntity c in widget.courses) c.id: c,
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
                label: const Text('All Week'),
                selected: _selectedDayFilter == 0,
                onSelected: (_) => setState(() => _selectedDayFilter = 0),
              ),
              const SizedBox(width: AppSpacing.xs),
              ...List<Widget>.generate(7, (int idx) {
                final int day = idx + 1;
                final bool isToday = DateTime.now().weekday == day;
                return Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: ChoiceChip(
                    label: Text(
                      isToday
                          ? '${ClassScheduleEntity.shortWeekdayNames[idx]} (Today)'
                          : ClassScheduleEntity.shortWeekdayNames[idx],
                    ),
                    selected: _selectedDayFilter == day,
                    onSelected: (_) => setState(() => _selectedDayFilter = day),
                  ),
                );
              }),
            ],
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: UniSphereEmptyState(
                      icon: Icons.schedule_rounded,
                      title: _selectedDayFilter == 0
                          ? 'Your weekly timetable is empty'
                          : 'No classes scheduled on ${ClassScheduleEntity.weekdayNames[_selectedDayFilter - 1]}',
                      description:
                          'Add lecture times, professor names, and classroom numbers to keep your week organized.',
                      actionLabel: 'Add Scheduled Class',
                      onAction: () => ScheduleFormSheet.show(
                        context,
                        courses: widget.courses,
                        initialDayOfWeek: _selectedDayFilter == 0
                            ? DateTime.now().weekday
                            : _selectedDayFilter,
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
                  itemCount: visible.length,
                  itemBuilder: (BuildContext context, int index) {
                    final ClassScheduleEntity slot = visible[index];
                    final bool showDayHeader =
                        _selectedDayFilter == 0 &&
                        (index == 0 ||
                            visible[index - 1].dayOfWeek != slot.dayOfWeek);
                    final Color accent =
                        courseMap[slot.courseId]?.accentColor ?? scheme.primary;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        if (showDayHeader) ...<Widget>[
                          Padding(
                            padding: EdgeInsets.only(
                              top: index == 0 ? 0 : AppSpacing.md,
                              bottom: AppSpacing.xs,
                            ),
                            child: Text(
                              slot.dayName,
                              style: textTheme.titleMedium,
                            ),
                          ),
                        ],
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: UniSphereCard(
                            child: Row(
                              children: <Widget>[
                                Container(
                                  width: 6,
                                  height: 54,
                                  decoration: BoxDecoration(
                                    color: accent,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        slot.formattedTimeRange,
                                        style: textTheme.labelLarge?.copyWith(
                                          color: accent,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        slot.courseName,
                                        style: textTheme.titleMedium,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${slot.classroom} • ${slot.professorName}',
                                        style: textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  tooltip: 'Class options',
                                  onSelected: (String action) async {
                                    if (action == 'edit') {
                                      await ScheduleFormSheet.show(
                                        context,
                                        courses: widget.courses,
                                        existingSchedule: slot,
                                      );
                                    } else if (action == 'delete') {
                                      final bool? ok =
                                          await UniSphereDialog.show(
                                            context,
                                            title: 'Remove class slot?',
                                            message:
                                                'Remove ${slot.courseName} (${slot.dayName}, ${slot.formattedTimeRange}) from your timetable?',
                                            confirmLabel: 'Remove',
                                            isDestructive: true,
                                          );
                                      if (ok == true) {
                                        await ref
                                            .read(schedulesProvider.notifier)
                                            .deleteSchedule(slot.id);
                                      }
                                    }
                                  },
                                  itemBuilder: (_) =>
                                      const <PopupMenuEntry<String>>[
                                        PopupMenuItem<String>(
                                          value: 'edit',
                                          child: Text('Edit Class'),
                                        ),
                                        PopupMenuItem<String>(
                                          value: 'delete',
                                          child: Text('Delete Class'),
                                        ),
                                      ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }
}
