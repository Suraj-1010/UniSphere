import 'package:unisphere/features/examination/domain/entities/exam_entities.dart';

/// Repository contract for Module 8: Examination Center (`quizzes`,
/// `quiz_questions`, and `quiz_attempts`).
///
/// Designed to accept both student-authored quizzes and Phase 7 AI-generated
/// quiz payloads via [saveQuizWithQuestions].
abstract interface class ExaminationRepository {
  bool get isCloudBacked;
  String get activeUserId;

  Future<List<QuizEntity>> fetchQuizzes();
  Future<QuizEntity> saveQuizWithQuestions(QuizEntity quiz);
  Future<void> deleteQuiz(String quizId);

  Future<List<QuizAttemptEntity>> fetchAttempts();
  Future<QuizAttemptEntity> recordAttempt(QuizAttemptEntity attempt);
}
