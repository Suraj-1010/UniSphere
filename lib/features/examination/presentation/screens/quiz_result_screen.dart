import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_error_state.dart';
import 'package:unisphere/features/examination/domain/entities/exam_entities.dart';
import 'package:unisphere/features/examination/presentation/providers/examination_providers.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';

/// Displays quiz score breakdown, correct-answer explanations, and a dedicated
/// Wrong-Answer Review filter.
class QuizResultScreen extends ConsumerStatefulWidget {
  const QuizResultScreen({
    required this.attemptId,
    super.key,
  });

  final String attemptId;

  @override
  ConsumerState<QuizResultScreen> createState() => _QuizResultScreenState();
}

class _QuizResultScreenState extends ConsumerState<QuizResultScreen> {
  bool _wrongAnswersOnly = false;

  @override
  Widget build(BuildContext context) {
    final List<QuizAttemptEntity> attempts =
        ref.watch(quizAttemptsProvider).value ?? const <QuizAttemptEntity>[];
    QuizAttemptEntity? attempt;
    for (final QuizAttemptEntity a in attempts) {
      if (a.id == widget.attemptId) {
        attempt = a;
        break;
      }
    }

    if (attempt == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Exam Results')),
        body: UniSphereErrorState(
          title: 'Attempt not found',
          message: 'Could not locate this quiz attempt.',
          onRetry: () => context.go(AppRoutes.examinations),
        ),
      );
    }

    final QuizAttemptEntity activeAttempt = attempt;
    final List<QuizEntity> quizzes =
        ref.watch(quizzesProvider).value ?? const <QuizEntity>[];
    QuizEntity? quiz;
    for (final QuizEntity q in quizzes) {
      if (q.id == activeAttempt.quizId) {
        quiz = q;
        break;
      }
    }

    final List<QuizQuestionEntity> allQuestions =
        quiz?.questions ?? const <QuizQuestionEntity>[];
    final List<QuizQuestionEntity> wrongQuestions = allQuestions.where((
      QuizQuestionEntity q,
    ) {
      final int? chosen = activeAttempt.selectedAnswers[q.id];
      return chosen == null || chosen != q.correctOptionIndex;
    }).toList();

    final List<QuizQuestionEntity> visibleQuestions = _wrongAnswersOnly
        ? wrongQuestions
        : allQuestions;

    final TextTheme textTheme = Theme.of(context).textTheme;
    final double pct = activeAttempt.scorePercentage;

    return Scaffold(
      appBar: AppBar(title: const Text('Score & Answer Review')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: ResponsiveLayout.horizontalPagePadding(context).add(
                const EdgeInsets.only(
                  top: AppSpacing.md,
                  bottom: AppSpacing.xxl,
                ),
              ),
              children: <Widget>[
                UniSphereCard(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    children: <Widget>[
                      StatusBadge(
                        label: activeAttempt.timedOut
                            ? 'Time Expired • Auto-Submitted'
                            : activeAttempt.courseName,
                        color: activeAttempt.timedOut
                            ? AppColors.warning
                            : AppColors.primaryIndigo,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        '${pct.toStringAsFixed(0)}%',
                        style: textTheme.displaySmall?.copyWith(
                          color: pct >= 70
                              ? AppColors.success
                              : AppColors.warning,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        '${activeAttempt.correctAnswers} of ${activeAttempt.totalQuestions} correct • ${activeAttempt.durationSeconds}s',
                        style: textTheme.bodyMedium,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        alignment: WrapAlignment.center,
                        children: <Widget>[
                          if (quiz != null)
                            UniSphereButton(
                              label: 'Retake Quiz',
                              icon: Icons.replay_rounded,
                              variant: UniSphereButtonVariant.secondary,
                              onPressed: () => context.pushReplacement(
                                AppRoutes.quizRunnerPath(quiz!.id),
                              ),
                            ),
                          UniSphereButton(
                            label: 'Back to Exam Center',
                            variant: UniSphereButtonVariant.outlined,
                            onPressed: () => context.pop(),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (allQuestions.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.lg),
                  SegmentedButton<bool>(
                    segments: <ButtonSegment<bool>>[
                      ButtonSegment<bool>(
                        value: false,
                        label: Text('All Questions (${allQuestions.length})'),
                      ),
                      ButtonSegment<bool>(
                        value: true,
                        label: Text(
                          'Wrong Answers (${wrongQuestions.length})',
                        ),
                      ),
                    ],
                    selected: <bool>{_wrongAnswersOnly},
                    onSelectionChanged: (Set<bool> selection) {
                      setState(() => _wrongAnswersOnly = selection.first);
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (visibleQuestions.isEmpty)
                    UniSphereCard(
                      child: Text(
                        'Perfect score! No wrong answers to review.',
                        style: textTheme.bodyMedium,
                      ),
                    )
                  else
                    ...visibleQuestions.map((QuizQuestionEntity q) {
                      final int? chosen = activeAttempt.selectedAnswers[q.id];
                      final bool isRight =
                          chosen != null && chosen == q.correctOptionIndex;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: UniSphereCard(
                          borderColor: (isRight
                                  ? AppColors.success
                                  : AppColors.error)
                              .withValues(alpha: 0.45),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  StatusBadge(
                                    label: isRight ? 'Correct' : 'Incorrect',
                                    color: isRight
                                        ? AppColors.success
                                        : AppColors.error,
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(q.questionText, style: textTheme.titleMedium),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                chosen != null && chosen < q.options.length
                                    ? 'Your answer: ${q.options[chosen]}'
                                    : 'Your answer: Unanswered',
                                style: textTheme.bodySmall?.copyWith(
                                  color: isRight
                                      ? AppColors.success
                                      : AppColors.error,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (!isRight) ...<Widget>[
                                const SizedBox(height: 2),
                                Text(
                                  'Correct answer: ${q.options[q.correctOptionIndex]}',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.success,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                              if (q.explanation.trim().isNotEmpty) ...<Widget>[
                                const SizedBox(height: AppSpacing.sm),
                                Container(
                                  padding: const EdgeInsets.all(AppSpacing.sm),
                                  decoration: BoxDecoration(
                                    color: AppColors.info.withValues(
                                      alpha: 0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      AppSpacing.radiusSm,
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      const Icon(
                                        Icons.lightbulb_outline_rounded,
                                        size: 18,
                                        color: AppColors.info,
                                      ),
                                      const SizedBox(width: AppSpacing.xs),
                                      Expanded(
                                        child: Text(
                                          q.explanation,
                                          style: textTheme.bodySmall,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
