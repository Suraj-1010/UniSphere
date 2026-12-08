import 'dart:async';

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
import 'package:uuid/uuid.dart';

/// Interactive multiple-choice practice test and timed examination runner.
class QuizRunnerScreen extends ConsumerStatefulWidget {
  const QuizRunnerScreen({
    required this.quizId,
    super.key,
  });

  final String quizId;

  @override
  ConsumerState<QuizRunnerScreen> createState() => _QuizRunnerScreenState();
}

class _QuizRunnerScreenState extends ConsumerState<QuizRunnerScreen> {
  static const Uuid _uuid = Uuid();

  final Map<String, int> _selectedAnswers = <String, int>{};
  late final DateTime _startedAt;
  Timer? _countdownTimer;
  int? _remainingSeconds;
  bool _timerInitialized = false;
  int _currentQuestionIndex = 0;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _startedAt = DateTime.now();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _initTimerIfNeeded(QuizEntity quiz) {
    if (_timerInitialized) {
      return;
    }
    _timerInitialized = true;
    if (quiz.isTimed) {
      _remainingSeconds = quiz.timeLimitMinutes! * 60;
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) {
          return;
        }
        final int current = _remainingSeconds ?? 0;
        if (current <= 1) {
          _countdownTimer?.cancel();
          setState(() => _remainingSeconds = 0);
          unawaited(_submitAttempt(quiz, timedOut: true));
        } else {
          setState(() => _remainingSeconds = current - 1);
        }
      });
    }
  }

  String _formatClock(int totalSeconds) {
    final int m = totalSeconds ~/ 60;
    final int s = totalSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Future<void> _submitAttempt(
    QuizEntity quiz, {
    bool timedOut = false,
  }) async {
    if (_submitting) {
      return;
    }
    _countdownTimer?.cancel();
    setState(() => _submitting = true);

    try {
      final ({int correctAnswers, List<QuizQuestionEntity> wrongQuestions})
      graded = QuizGrader.evaluate(
        quiz: quiz,
        selectedAnswers: _selectedAnswers,
      );

      final String userId = ref
          .read(examinationRepositoryProvider)
          .activeUserId;
      final int elapsedSeconds = DateTime.now()
          .difference(_startedAt)
          .inSeconds
          .clamp(1, 86400);

      final QuizAttemptEntity attempt = QuizAttemptEntity(
        id: _uuid.v4(),
        quizId: quiz.id,
        userId: userId,
        quizTitle: quiz.title,
        courseName: quiz.courseName,
        totalQuestions: quiz.questions.length,
        correctAnswers: graded.correctAnswers,
        durationSeconds: elapsedSeconds,
        timedOut: timedOut,
        selectedAnswers: Map<String, int>.from(_selectedAnswers),
        completedAt: DateTime.now(),
      );

      final QuizAttemptEntity saved = await ref
          .read(quizAttemptsProvider.notifier)
          .recordAttempt(attempt);

      if (mounted) {
        context.pushReplacement(AppRoutes.quizResultPath(saved.id));
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<QuizEntity> quizzes =
        ref.watch(quizzesProvider).value ?? const <QuizEntity>[];
    QuizEntity? matched;
    for (final QuizEntity q in quizzes) {
      if (q.id == widget.quizId) {
        matched = q;
        break;
      }
    }

    if (matched == null || matched.questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Examination')),
        body: UniSphereErrorState(
          title: 'Quiz unavailable',
          message: 'This quiz could not be loaded.',
          onRetry: () => context.pop(),
        ),
      );
    }

    final QuizEntity quiz = matched;
    _initTimerIfNeeded(quiz);

    final QuizQuestionEntity currentQuestion =
        quiz.questions[_currentQuestionIndex];
    final int? chosenOption = _selectedAnswers[currentQuestion.id];
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isLast = _currentQuestionIndex == quiz.questions.length - 1;

    return Scaffold(
      appBar: AppBar(
        title: Text(quiz.title),
        actions: <Widget>[
          if (_remainingSeconds != null)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.md),
              child: StatusBadge(
                label: _formatClock(_remainingSeconds!),
                color: _remainingSeconds! < 60
                    ? AppColors.error
                    : AppColors.warning,
                icon: Icons.timer_outlined,
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Padding(
              padding: ResponsiveLayout.horizontalPagePadding(context).add(
                const EdgeInsets.symmetric(vertical: AppSpacing.md),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'Question ${_currentQuestionIndex + 1} of ${quiz.questions.length} • ${quiz.courseName}',
                    style: textTheme.titleSmall,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  LinearProgressIndicator(
                    value: (_currentQuestionIndex + 1) / quiz.questions.length,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Expanded(
                    child: ListView(
                      children: <Widget>[
                        UniSphereCard(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Text(
                            currentQuestion.questionText,
                            style: textTheme.titleLarge,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        ...List<Widget>.generate(
                          currentQuestion.options.length,
                          (int idx) {
                            final bool selected = chosenOption == idx;
                            final String letter = String.fromCharCode(65 + idx);
                            return Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.sm,
                              ),
                              child: UniSphereCard(
                                borderColor: selected ? scheme.primary : null,
                                backgroundColor: selected
                                    ? scheme.primaryContainer.withValues(
                                        alpha: 0.45,
                                      )
                                    : null,
                                onTap: () {
                                  setState(() {
                                    _selectedAnswers[currentQuestion.id] = idx;
                                  });
                                },
                                child: Row(
                                  children: <Widget>[
                                    CircleAvatar(
                                      radius: 15,
                                      backgroundColor: selected
                                          ? scheme.primary
                                          : scheme.surfaceContainerHighest,
                                      child: Text(
                                        letter,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: selected
                                              ? scheme.onPrimary
                                              : scheme.onSurface,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: Text(
                                        currentQuestion.options[idx],
                                        style: textTheme.bodyLarge,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: <Widget>[
                      if (_currentQuestionIndex > 0) ...<Widget>[
                        Expanded(
                          child: UniSphereButton(
                            label: 'Previous',
                            variant: UniSphereButtonVariant.outlined,
                            onPressed: () {
                              setState(() => _currentQuestionIndex -= 1);
                            },
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                      ],
                      Expanded(
                        child: isLast
                            ? UniSphereButton(
                                label: 'Submit Exam',
                                icon: Icons.check_circle_outline_rounded,
                                isLoading: _submitting,
                                onPressed: () => _submitAttempt(quiz),
                              )
                            : UniSphereButton(
                                label: 'Next Question',
                                icon: Icons.arrow_forward_rounded,
                                onPressed: () {
                                  setState(() => _currentQuestionIndex += 1);
                                },
                              ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
