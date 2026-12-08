import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/utils/validators.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_section_header.dart';
import 'package:unisphere/core/widgets/unisphere_text_field.dart';
import 'package:unisphere/features/academic/domain/entities/assignment_entity.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';
import 'package:unisphere/features/profile/presentation/providers/user_preferences_provider.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';
import 'package:unisphere/features/study/presentation/providers/study_providers.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';
import 'package:uuid/uuid.dart';

/// Focus & Planner tab combining Exam Countdowns, Pomodoro Timer, Weekly Study
/// Statistics, and the Daily Study Planner checklist.
class FocusAndPlannerTab extends ConsumerWidget {
  const FocusAndPlannerTab({
    required this.courses,
    required this.upcomingExams,
    required this.plannerTasks,
    required this.analytics,
    super.key,
  });

  final List<CourseEntity> courses;
  final List<AssignmentEntity> upcomingExams;
  final List<StudyPlanTask> plannerTasks;
  final StudyAnalyticsSummary analytics;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PomodoroTimerState timer = ref.watch(pomodoroTimerProvider);
    final int dailyGoalMinutes = ref
        .watch(userPreferencesProvider)
        .dailyStudyGoalMinutes;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    final List<String> subjectChoices = <String>{
      'General Study',
      timer.subjectName,
      ...courses.map((CourseEntity c) => c.name),
    }.toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        96,
      ),
      children: <Widget>[
        if (upcomingExams.isNotEmpty) ...<Widget>[
          _ExamCountdownBanner(exam: upcomingExams.first),
          const SizedBox(height: AppSpacing.md),
        ],
        UniSphereCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            children: <Widget>[
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                alignment: WrapAlignment.center,
                children: PomodoroPreset.values.map((PomodoroPreset preset) {
                  return ChoiceChip(
                    label: Text(preset.label),
                    selected: timer.preset == preset,
                    onSelected: (_) => ref
                        .read(pomodoroTimerProvider.notifier)
                        .selectPreset(preset),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: timer.subjectName,
                decoration: const InputDecoration(
                  labelText: 'Focus Subject',
                  prefixIcon: Icon(Icons.menu_book_outlined),
                ),
                items: subjectChoices.map((String subject) {
                  return DropdownMenuItem<String>(
                    value: subject,
                    child: Text(subject, overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
                onChanged: timer.isRunning
                    ? null
                    : (String? value) {
                        if (value != null) {
                          CourseEntity? matched;
                          for (final CourseEntity c in courses) {
                            if (c.name == value) {
                              matched = c;
                              break;
                            }
                          }
                          ref.read(pomodoroTimerProvider.notifier).setSubject(
                                subjectName: value,
                                courseId: matched?.id,
                              );
                        }
                      },
              ),
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: 176,
                height: 176,
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    SizedBox(
                      width: 176,
                      height: 176,
                      child: CircularProgressIndicator(
                        value: timer.progress.clamp(0.0, 1.0),
                        strokeWidth: 10,
                        backgroundColor: scheme.surfaceContainerHighest,
                        color: timer.preset.isBreak
                            ? AppColors.success
                            : AppColors.primaryIndigo,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          timer.formattedClock,
                          style: textTheme.displaySmall,
                        ),
                        Text(
                          timer.preset.isBreak ? 'Break Mode' : 'Focus Mode',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                alignment: WrapAlignment.center,
                children: <Widget>[
                  UniSphereButton(
                    label: timer.isRunning ? 'Pause' : 'Start Timer',
                    icon: timer.isRunning
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    onPressed: () =>
                        ref.read(pomodoroTimerProvider.notifier).toggleRunning(),
                  ),
                  UniSphereButton(
                    label: 'Reset',
                    icon: Icons.replay_rounded,
                    variant: UniSphereButtonVariant.outlined,
                    onPressed: () =>
                        ref.read(pomodoroTimerProvider.notifier).reset(),
                  ),
                  if (!timer.preset.isBreak)
                    UniSphereButton(
                      label: 'Complete & Log',
                      icon: Icons.check_circle_outline_rounded,
                      variant: UniSphereButtonVariant.secondary,
                      onPressed: () async {
                        final StudySessionEntity? logged = await ref
                            .read(pomodoroTimerProvider.notifier)
                            .completeCurrentFocusSession();
                        if (context.mounted && logged != null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Logged ${logged.durationMinutes}m for ${logged.subjectName}.',
                              ),
                            ),
                          );
                        }
                      },
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              TextButton.icon(
                onPressed: () => _showManualSessionSheet(context, ref, courses),
                icon: const Icon(Icons.add_task_rounded, size: 18),
                label: const Text('Log Custom Study Session'),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        const UniSphereSectionHeader(
          title: 'Study Progress & Weekly Analytics',
          subtitle: 'Consistent daily habits build strong exam readiness',
        ),
        const SizedBox(height: AppSpacing.sm),
        UniSphereCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  StatusBadge(
                    label:
                        'Today: ${DateTimeFormatter.formatMinutesDuration(analytics.todayMinutes)} / ${DateTimeFormatter.formatMinutesDuration(dailyGoalMinutes)}',
                    color: AppColors.primaryIndigo,
                    icon: Icons.today_rounded,
                  ),
                  StatusBadge(
                    label:
                        '7-Day Total: ${DateTimeFormatter.formatMinutesDuration(analytics.weekTotalMinutes)}',
                    color: AppColors.primaryBlue,
                    icon: Icons.bar_chart_rounded,
                  ),
                  StatusBadge(
                    label: '${analytics.totalSessionsCount} Sessions',
                    color: AppColors.success,
                    icon: Icons.bolt_rounded,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              _WeeklyStudyBarChart(
                minutesByDay: analytics.lastSevenDaysMinutes,
                dailyGoalMinutes: dailyGoalMinutes,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        UniSphereSectionHeader(
          title: 'Study Planner (${plannerTasks.length})',
          subtitle: 'Plan concrete study blocks for today',
          actionLabel: 'Add Task',
          onAction: () => _showAddPlanTaskSheet(context, ref, courses),
        ),
        const SizedBox(height: AppSpacing.sm),
        UniSphereCard(
          child: plannerTasks.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Text(
                    'No planned study tasks yet. Tap "Add Task" to outline your next study block.',
                    style: textTheme.bodyMedium,
                  ),
                )
              : Column(
                  children: plannerTasks.map((StudyPlanTask task) {
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Checkbox(
                        value: task.isCompleted,
                        onChanged: (_) => ref
                            .read(studyPlannerProvider.notifier)
                            .toggleTask(task.id),
                      ),
                      title: Text(
                        task.title,
                        style: textTheme.titleSmall?.copyWith(
                          decoration: task.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      subtitle: Text(
                        '${task.subjectName} • ${DateTimeFormatter.formatMinutesDuration(task.targetMinutes)}',
                        style: textTheme.bodySmall,
                      ),
                      trailing: IconButton(
                        tooltip: 'Remove task',
                        onPressed: () => ref
                            .read(studyPlannerProvider.notifier)
                            .deleteTask(task.id),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                        ),
                      ),
                    );
                  }).toList(),
                ),
        ),
      ],
    );
  }

  Future<void> _showManualSessionSheet(
    BuildContext context,
    WidgetRef ref,
    List<CourseEntity> courses,
  ) async {
    const Uuid uuid = Uuid();
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    final TextEditingController subjectCtrl = TextEditingController(
      text: courses.isNotEmpty ? courses.first.name : 'General Study',
    );
    final TextEditingController minutesCtrl = TextEditingController(text: '45');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheetCtx) {
        final double inset = MediaQuery.viewInsetsOf(sheetCtx).bottom;
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.xl + inset,
            ),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'Log Study Session',
                    style: Theme.of(sheetCtx).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  UniSphereTextField(
                    label: 'Subject',
                    controller: subjectCtrl,
                    validator: (String? v) =>
                        Validators.requiredText(v, fieldName: 'Subject'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  UniSphereTextField(
                    label: 'Duration (Minutes)',
                    controller: minutesCtrl,
                    keyboardType: TextInputType.number,
                    validator: (String? v) {
                      final int? mins = int.tryParse((v ?? '').trim());
                      if (mins == null || mins < 1 || mins > 720) {
                        return 'Enter minutes between 1 and 720.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  UniSphereButton(
                    label: 'Save Study Session',
                    expand: true,
                    onPressed: () async {
                      if (!(formKey.currentState?.validate() ?? false)) {
                        return;
                      }
                      final String userId = ref
                          .read(studyRepositoryProvider)
                          .activeUserId;
                      await ref.read(studySessionsProvider.notifier).logSession(
                            StudySessionEntity(
                              id: uuid.v4(),
                              userId: userId,
                              subjectName: subjectCtrl.text.trim(),
                              durationMinutes: int.parse(
                                minutesCtrl.text.trim(),
                              ),
                              sessionType: StudySessionType.manual,
                              completedAt: DateTime.now(),
                            ),
                          );
                      if (sheetCtx.mounted) {
                        Navigator.of(sheetCtx).pop();
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showAddPlanTaskSheet(
    BuildContext context,
    WidgetRef ref,
    List<CourseEntity> courses,
  ) async {
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    final TextEditingController titleCtrl = TextEditingController();
    final TextEditingController subjectCtrl = TextEditingController(
      text: courses.isNotEmpty ? courses.first.name : 'General Study',
    );
    final TextEditingController minsCtrl = TextEditingController(text: '30');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheetCtx) {
        final double inset = MediaQuery.viewInsetsOf(sheetCtx).bottom;
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.xl + inset,
            ),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'Add Study Plan Task',
                    style: Theme.of(sheetCtx).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  UniSphereTextField(
                    label: 'Task Title',
                    controller: titleCtrl,
                    hintText: 'Review Chapter 5 Recursion Proofs',
                    validator: (String? v) =>
                        Validators.requiredText(v, fieldName: 'Task title'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  UniSphereTextField(
                    label: 'Subject',
                    controller: subjectCtrl,
                    validator: (String? v) =>
                        Validators.requiredText(v, fieldName: 'Subject'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  UniSphereTextField(
                    label: 'Target Minutes',
                    controller: minsCtrl,
                    keyboardType: TextInputType.number,
                    validator: (String? v) {
                      final int? m = int.tryParse((v ?? '').trim());
                      if (m == null || m < 5 || m > 480) {
                        return 'Enter target minutes between 5 and 480.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  UniSphereButton(
                    label: 'Add to Study Plan',
                    expand: true,
                    onPressed: () async {
                      if (!(formKey.currentState?.validate() ?? false)) {
                        return;
                      }
                      await ref.read(studyPlannerProvider.notifier).addTask(
                            title: titleCtrl.text,
                            subjectName: subjectCtrl.text,
                            targetMinutes: int.parse(minsCtrl.text.trim()),
                          );
                      if (sheetCtx.mounted) {
                        Navigator.of(sheetCtx).pop();
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ExamCountdownBanner extends StatelessWidget {
  const _ExamCountdownBanner({required this.exam});

  final AssignmentEntity exam;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Duration remaining = exam.dueDate.difference(DateTime.now());
    final String countdownLabel = remaining.isNegative
        ? 'Today / Past Due'
        : '${remaining.inDays}d ${remaining.inHours % 24}h remaining';

    return UniSphereCard(
      borderColor: AppColors.warning.withValues(alpha: 0.45),
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
            child: const Icon(
              Icons.hourglass_bottom_rounded,
              color: AppColors.warning,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Next Exam: ${exam.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall,
                ),
                Text(
                  '${exam.courseName} • ${DateTimeFormatter.formatShortDateTime(exam.dueDate)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          StatusBadge(
            label: countdownLabel,
            color: AppColors.warning,
          ),
        ],
      ),
    );
  }
}

class _WeeklyStudyBarChart extends StatelessWidget {
  const _WeeklyStudyBarChart({
    required this.minutesByDay,
    required this.dailyGoalMinutes,
  });

  final List<int> minutesByDay;
  final int dailyGoalMinutes;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final DateTime today = DateTime.now();
    int maxVal = dailyGoalMinutes > 0 ? dailyGoalMinutes : 60;
    for (final int m in minutesByDay) {
      if (m > maxVal) {
        maxVal = m;
      }
    }

    return SizedBox(
      height: 116,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List<Widget>.generate(7, (int index) {
          final DateTime date = today.subtract(Duration(days: 6 - index));
          final int mins = minutesByDay[index];
          final double heightFactor = (mins / maxVal).clamp(0.06, 1.0);
          final bool isToday = index == 6;

          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  Text(
                    mins > 0 ? '${mins}m' : '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10),
                  ),
                  const SizedBox(height: 4),
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        heightFactor: heightFactor,
                        widthFactor: 0.65,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: mins == 0
                                ? scheme.surfaceContainerHighest
                                : (isToday
                                      ? AppColors.primaryIndigo
                                      : AppColors.primaryBlue),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    DateFormat('E').format(date),
                    maxLines: 1,
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}
