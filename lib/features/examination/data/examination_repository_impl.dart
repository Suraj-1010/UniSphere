import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/features/examination/domain/entities/exam_entities.dart';
import 'package:unisphere/features/examination/domain/examination_repository.dart';

/// Cloud-backed [ExaminationRepository] persisting `quizzes`, `quiz_questions`,
/// and `quiz_attempts` in Supabase PostgreSQL.
class SupabaseExaminationRepository implements ExaminationRepository {
  const SupabaseExaminationRepository({
    required this.client,
    required this.prefs,
    required this.activeUserId,
  });

  final SupabaseClient client;
  final SharedPreferences prefs;

  @override
  final String activeUserId;

  @override
  bool get isCloudBacked => true;

  @override
  Future<List<QuizEntity>> fetchQuizzes() async {
    try {
      final List<Map<String, dynamic>> quizRows = await client
          .from('quizzes')
          .select('*, quiz_questions(*)')
          .eq('user_id', activeUserId)
          .order('created_at', ascending: false);

      return quizRows.map((Map<String, dynamic> row) {
        final List<dynamic> qRaw =
            (row['quiz_questions'] as List<dynamic>?) ?? const <dynamic>[];
        final List<QuizQuestionEntity> questions = qRaw
            .map(
              (dynamic item) =>
                  QuizQuestionEntity.fromJson(item as Map<String, dynamic>),
            )
            .toList();
        return QuizEntity.fromJson(
          row,
          externalQuestions: questions,
          syncedOverride: true,
        );
      }).toList();
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not load quizzes (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<QuizEntity> saveQuizWithQuestions(QuizEntity quiz) async {
    _validateQuiz(quiz);
    try {
      final Map<String, dynamic> quizPayload = quiz
          .toJson(includeQuestions: false)
        ..remove('is_synced')
        ..['user_id'] = activeUserId;

      final Map<String, dynamic> savedQuiz = await client
          .from('quizzes')
          .upsert(quizPayload)
          .select()
          .single();

      await client
          .from('quiz_questions')
          .delete()
          .eq('quiz_id', quiz.id)
          .eq('user_id', activeUserId);

      final List<Map<String, dynamic>> questionPayloads = quiz.questions
          .asMap()
          .entries
          .map((MapEntry<int, QuizQuestionEntity> entry) {
            return entry.value.toJson()
              ..['quiz_id'] = quiz.id
              ..['user_id'] = activeUserId
              ..['sort_order'] = entry.key;
          })
          .toList();

      final List<Map<String, dynamic>> savedQuestions = await client
          .from('quiz_questions')
          .insert(questionPayloads)
          .select();

      return QuizEntity.fromJson(
        savedQuiz,
        externalQuestions: savedQuestions
            .map(QuizQuestionEntity.fromJson)
            .toList(),
        syncedOverride: true,
      );
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not save quiz (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<void> deleteQuiz(String quizId) async {
    try {
      await client
          .from('quizzes')
          .delete()
          .eq('id', quizId)
          .eq('user_id', activeUserId);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not delete quiz (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<List<QuizAttemptEntity>> fetchAttempts() async {
    try {
      final List<Map<String, dynamic>> rows = await client
          .from('quiz_attempts')
          .select()
          .eq('user_id', activeUserId)
          .order('completed_at', ascending: false);

      return rows
          .map(
            (Map<String, dynamic> r) =>
                QuizAttemptEntity.fromJson(r, syncedOverride: true),
          )
          .toList();
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not load quiz history (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<QuizAttemptEntity> recordAttempt(QuizAttemptEntity attempt) async {
    try {
      final Map<String, dynamic> payload = attempt
          .copyWith(isSynced: true)
          .toJson()
        ..remove('is_synced')
        ..['user_id'] = activeUserId;

      final Map<String, dynamic> saved = await client
          .from('quiz_attempts')
          .upsert(payload)
          .select()
          .single();

      return QuizAttemptEntity.fromJson(saved, syncedOverride: true);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not save quiz score (${e.message}).',
        cause: e,
      );
    }
  }
}

/// Local-persistence [ExaminationRepository] backed by [SharedPreferences].
class LocalExaminationRepository implements ExaminationRepository {
  const LocalExaminationRepository(this._prefs);

  final SharedPreferences _prefs;

  static const String _quizzesKey = 'unisphere.local.exam.quizzes';
  static const String _attemptsKey = 'unisphere.local.exam.attempts';

  @override
  bool get isCloudBacked => false;

  @override
  String get activeUserId => 'local';

  @override
  Future<List<QuizEntity>> fetchQuizzes() async {
    final String? raw = _prefs.getString(_quizzesKey);
    if (raw == null || raw.isEmpty) {
      return <QuizEntity>[];
    }
    final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
    return list
        .map(
          (dynamic item) => QuizEntity.fromJson(
            item as Map<String, dynamic>,
            syncedOverride: false,
          ),
        )
        .toList();
  }

  @override
  Future<QuizEntity> saveQuizWithQuestions(QuizEntity quiz) async {
    _validateQuiz(quiz);
    final QuizEntity stored = quiz.copyWith(isSynced: false);
    final List<QuizEntity> current = await fetchQuizzes();
    final int idx = current.indexWhere((q) => q.id == stored.id);
    if (idx >= 0) {
      current[idx] = stored;
    } else {
      current.insert(0, stored);
    }
    await _prefs.setString(
      _quizzesKey,
      jsonEncode(current.map((e) => e.toJson()).toList()),
    );
    return stored;
  }

  @override
  Future<void> deleteQuiz(String quizId) async {
    final List<QuizEntity> current = await fetchQuizzes();
    current.removeWhere((QuizEntity q) => q.id == quizId);
    await _prefs.setString(
      _quizzesKey,
      jsonEncode(current.map((e) => e.toJson()).toList()),
    );

    final List<QuizAttemptEntity> attempts = await fetchAttempts();
    attempts.removeWhere((QuizAttemptEntity a) => a.quizId == quizId);
    await _prefs.setString(
      _attemptsKey,
      jsonEncode(attempts.map((e) => e.toJson()).toList()),
    );
  }

  @override
  Future<List<QuizAttemptEntity>> fetchAttempts() async {
    final String? raw = _prefs.getString(_attemptsKey);
    if (raw == null || raw.isEmpty) {
      return <QuizAttemptEntity>[];
    }
    final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
    final List<QuizAttemptEntity> items = list
        .map(
          (dynamic item) => QuizAttemptEntity.fromJson(
            item as Map<String, dynamic>,
            syncedOverride: false,
          ),
        )
        .toList();
    items.sort(
      (QuizAttemptEntity a, QuizAttemptEntity b) =>
          b.completedAt.compareTo(a.completedAt),
    );
    return items;
  }

  @override
  Future<QuizAttemptEntity> recordAttempt(QuizAttemptEntity attempt) async {
    final QuizAttemptEntity stored = attempt.copyWith(isSynced: false);
    final List<QuizAttemptEntity> current = await fetchAttempts();
    current.insert(0, stored);
    await _prefs.setString(
      _attemptsKey,
      jsonEncode(current.map((e) => e.toJson()).toList()),
    );
    return stored;
  }
}

void _validateQuiz(QuizEntity quiz) {
  if (quiz.questions.isEmpty) {
    throw const AppException(
      code: 'empty_quiz',
      message: 'A quiz must contain at least one question.',
    );
  }
  for (final QuizQuestionEntity q in quiz.questions) {
    if (q.options.length < 2 || q.options.length > 6) {
      throw const AppException(
        code: 'invalid_options_count',
        message: 'Each question must have between 2 and 6 answer options.',
      );
    }
    if (q.correctOptionIndex < 0 || q.correctOptionIndex >= q.options.length) {
      throw const AppException(
        code: 'invalid_correct_index',
        message: 'Correct option index is out of range.',
      );
    }
  }
}
