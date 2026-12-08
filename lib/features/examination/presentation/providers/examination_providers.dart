import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/services/supabase_service.dart';
import 'package:unisphere/features/authentication/domain/entities/auth_user_entity.dart';
import 'package:unisphere/features/authentication/presentation/providers/auth_providers.dart';
import 'package:unisphere/features/examination/data/examination_repository_impl.dart';
import 'package:unisphere/features/examination/domain/entities/exam_entities.dart';
import 'package:unisphere/features/examination/domain/examination_repository.dart';

final Provider<ExaminationRepository> examinationRepositoryProvider =
    Provider<ExaminationRepository>((Ref ref) {
  final SharedPreferences prefs = ref
      .watch(preferencesServiceProvider)
      .sharedPreferences;
  final SupabaseClient? client = ref.watch(supabaseClientProvider);
  final AuthSessionUser? user = ref.watch(currentAuthUserProvider);

  if (client != null && user != null) {
    return SupabaseExaminationRepository(
      client: client,
      prefs: prefs,
      activeUserId: user.id,
    );
  }
  return LocalExaminationRepository(prefs);
});

class QuizzesNotifier extends AsyncNotifier<List<QuizEntity>> {
  @override
  Future<List<QuizEntity>> build() {
    return ref.watch(examinationRepositoryProvider).fetchQuizzes();
  }

  Future<QuizEntity> saveQuiz(QuizEntity quiz) async {
    final QuizEntity saved = await ref
        .read(examinationRepositoryProvider)
        .saveQuizWithQuestions(quiz);
    ref.invalidateSelf();
    await future;
    return saved;
  }

  Future<void> deleteQuiz(String quizId) async {
    await ref.read(examinationRepositoryProvider).deleteQuiz(quizId);
    ref.invalidateSelf();
    ref.invalidate(quizAttemptsProvider);
    await future;
  }
}

final AsyncNotifierProvider<QuizzesNotifier, List<QuizEntity>> quizzesProvider =
    AsyncNotifierProvider<QuizzesNotifier, List<QuizEntity>>(
      QuizzesNotifier.new,
    );

class QuizAttemptsNotifier extends AsyncNotifier<List<QuizAttemptEntity>> {
  @override
  Future<List<QuizAttemptEntity>> build() {
    return ref.watch(examinationRepositoryProvider).fetchAttempts();
  }

  Future<QuizAttemptEntity> recordAttempt(QuizAttemptEntity attempt) async {
    final QuizAttemptEntity saved = await ref
        .read(examinationRepositoryProvider)
        .recordAttempt(attempt);
    ref.invalidateSelf();
    await future;
    return saved;
  }
}

final AsyncNotifierProvider<QuizAttemptsNotifier, List<QuizAttemptEntity>>
quizAttemptsProvider =
    AsyncNotifierProvider<QuizAttemptsNotifier, List<QuizAttemptEntity>>(
      QuizAttemptsNotifier.new,
    );

final Provider<ExamPerformanceSummary> examPerformanceProvider =
    Provider<ExamPerformanceSummary>((Ref ref) {
  final List<QuizAttemptEntity> attempts =
      ref.watch(quizAttemptsProvider).value ?? const <QuizAttemptEntity>[];
  return ExamPerformanceSummary.fromAttempts(attempts);
});
