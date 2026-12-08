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
import 'package:unisphere/core/widgets/unisphere_dialog.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/core/widgets/unisphere_section_header.dart';
import 'package:unisphere/features/examination/domain/entities/exam_entities.dart';
import 'package:unisphere/features/examination/presentation/providers/examination_providers.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';

/// Module 8: Examination Center featuring course-based quizzes, timed exams,
/// performance progress charts, and quiz attempt history.
class ExaminationCenterScreen extends ConsumerWidget {
  const ExaminationCenterScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<QuizEntity> quizzes =
        ref.watch(quizzesProvider).value ?? const <QuizEntity>[];
    final List<QuizAttemptEntity> attempts =
        ref.watch(quizAttemptsProvider).value ?? const <QuizAttemptEntity>[];
    final ExamPerformanceSummary performance = ref.watch(
      examPerformanceProvider,
    );
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Examination Center'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Create Quiz',
            onPressed: () => context.push(AppRoutes.quizCreate),
            icon: const Icon(Icons.add_circle_outline_rounded),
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
                UniSphereCard(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Performance & Score Progress',
                        style: textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        children: <Widget>[
                          StatusBadge(
                            label: performance.averageScorePercentage != null
                                ? 'Average: ${performance.averageScorePercentage!.toStringAsFixed(0)}%'
                                : 'Average: --%',
                            color: AppColors.primaryIndigo,
                            icon: Icons.analytics_outlined,
                          ),
                          StatusBadge(
                            label: performance.bestScorePercentage != null
                                ? 'Best: ${performance.bestScorePercentage!.toStringAsFixed(0)}%'
                                : 'Best: --%',
                            color: AppColors.success,
                            icon: Icons.emoji_events_outlined,
                          ),
                          StatusBadge(
                            label: '${performance.totalAttempts} Attempts',
                            color: AppColors.primaryBlue,
                            icon: Icons.history_rounded,
                          ),
                        ],
                      ),
                      if (performance
                          .recentScoresChronological
                          .isNotEmpty) ...<Widget>[
                        const SizedBox(height: AppSpacing.md),
                        SizedBox(
                          height: 92,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: performance.recentScoresChronological.map(
                              (double score) {
                                return Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: <Widget>[
                                        Text(
                                          '${score.round()}%',
                                          style: const TextStyle(fontSize: 10),
                                        ),
                                        const SizedBox(height: 4),
                                        Expanded(
                                          child: Align(
                                            alignment: Alignment.bottomCenter,
                                            child: FractionallySizedBox(
                                              heightFactor: (score / 100.0)
                                                  .clamp(0.08, 1.0),
                                              widthFactor: 0.6,
                                              child: DecoratedBox(
                                                decoration: BoxDecoration(
                                                  color: score >= 70
                                                      ? AppColors.success
                                                      : AppColors.warning,
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ).toList(),
                          ),
                        ),
                      ] else ...<Widget>[
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Complete practice quizzes to chart your accuracy trend over time.',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                UniSphereSectionHeader(
                  title: 'Quizzes & Practice Exams (${quizzes.length})',
                  subtitle: 'Manual & AI-ready multiple-choice assessments',
                  actionLabel: 'Create Quiz',
                  onAction: () => context.push(AppRoutes.quizCreate),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (quizzes.isEmpty)
                  UniSphereCard(
                    child: UniSphereEmptyState(
                      icon: Icons.quiz_outlined,
                      title: 'No practice quizzes yet',
                      description:
                          'Create custom course quizzes or timed practice examinations with answer explanations.',
                      actionLabel: 'Build Your First Quiz',
                      onAction: () => context.push(AppRoutes.quizCreate),
                      compact: true,
                    ),
                  )
                else
                  ...quizzes.map((QuizEntity quiz) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: UniSphereCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        quiz.title,
                                        style: textTheme.titleMedium,
                                      ),
                                      Text(
                                        '${quiz.courseName} • ${quiz.questions.length} ${quiz.questions.length == 1 ? 'question' : 'questions'}',
                                        style: textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Delete quiz',
                                  onPressed: () async {
                                    final bool? ok =
                                        await UniSphereDialog.show(
                                          context,
                                          title: 'Delete "${quiz.title}"?',
                                          message:
                                              'Deletes this quiz and its score history.',
                                          confirmLabel: 'Delete',
                                          isDestructive: true,
                                        );
                                    if (ok == true) {
                                      await ref
                                          .read(quizzesProvider.notifier)
                                          .deleteQuiz(quiz.id);
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xs,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: <Widget>[
                                StatusBadge(
                                  label: quiz.isTimed
                                      ? 'Timed (${quiz.timeLimitMinutes}m)'
                                      : 'Practice Mode',
                                  color: quiz.isTimed
                                      ? AppColors.warning
                                      : AppColors.primaryBlue,
                                  icon: quiz.isTimed
                                      ? Icons.timer_outlined
                                      : Icons.menu_book_outlined,
                                ),
                                if (quiz.sourceType ==
                                    QuizSourceType.aiGenerated)
                                  const StatusBadge(
                                    label: 'AI Generated',
                                    color: AppColors.accentPurple,
                                    icon: Icons.auto_awesome_rounded,
                                  ),
                                UniSphereButton(
                                  label: quiz.isTimed
                                      ? 'Start Timed Exam'
                                      : 'Start Practice',
                                  icon: Icons.play_arrow_rounded,
                                  onPressed: () => context.push(
                                    AppRoutes.quizRunnerPath(quiz.id),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: AppSpacing.lg),
                UniSphereSectionHeader(
                  title: 'Quiz History (${attempts.length})',
                  subtitle: 'Tap any attempt to review wrong answers',
                ),
                const SizedBox(height: AppSpacing.sm),
                if (attempts.isEmpty)
                  UniSphereCard(
                    child: Text(
                      'Completed quiz attempts and scores will appear here.',
                      style: textTheme.bodyMedium,
                    ),
                  )
                else
                  ...attempts.map((QuizAttemptEntity attempt) {
                    final double pct = attempt.scorePercentage;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: UniSphereCard(
                        onTap: () => context.push(
                          AppRoutes.quizResultPath(attempt.id),
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    attempt.quizTitle,
                                    style: textTheme.titleSmall,
                                  ),
                                  Text(
                                    '${attempt.courseName} • ${DateTimeFormatter.formatShortDateTime(attempt.completedAt)}',
                                    style: textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            StatusBadge(
                              label:
                                  '${pct.toStringAsFixed(0)}% (${attempt.correctAnswers}/${attempt.totalQuestions})',
                              color: pct >= 70
                                  ? AppColors.success
                                  : AppColors.warning,
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: scheme.onSurfaceVariant,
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
        onPressed: () => context.push(AppRoutes.quizCreate),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New Quiz'),
      ),
    );
  }
}
