enum QuizSourceType {
  manual,
  aiGenerated;

  String get dbValue => switch (this) {
        QuizSourceType.manual => 'manual',
        QuizSourceType.aiGenerated => 'ai_generated',
      };

  static QuizSourceType fromValue(String raw) =>
      raw == 'ai_generated' ? QuizSourceType.aiGenerated : QuizSourceType.manual;
}

/// Multiple-choice question mapped to `public.quiz_questions`.
class QuizQuestionEntity {
  const QuizQuestionEntity({
    required this.id,
    required this.quizId,
    required this.userId,
    required this.sortOrder,
    required this.questionText,
    required this.options,
    required this.correctOptionIndex,
    required this.explanation,
  });

  final String id;
  final String quizId;
  final String userId;
  final int sortOrder;
  final String questionText;
  final List<String> options;
  final int correctOptionIndex;
  final String explanation;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'quiz_id': quizId,
      'user_id': userId,
      'sort_order': sortOrder,
      'question_text': questionText.trim(),
      'options': options.map((String o) => o.trim()).toList(),
      'correct_option_index': correctOptionIndex,
      'explanation': explanation.trim(),
    };
  }

  factory QuizQuestionEntity.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawOpts =
        (json['options'] as List<dynamic>?) ?? const <dynamic>[];
    return QuizQuestionEntity(
      id: json['id'] as String,
      quizId: json['quiz_id'] as String,
      userId: (json['user_id'] as String?) ?? 'local',
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      questionText: (json['question_text'] as String?) ?? '',
      options: rawOpts.map((dynamic e) => e.toString()).toList(),
      correctOptionIndex: (json['correct_option_index'] as num?)?.toInt() ?? 0,
      explanation: (json['explanation'] as String?) ?? '',
    );
  }
}

/// Course-based or custom practice quiz / timed examination mapped to
/// `public.quizzes`.
class QuizEntity {
  const QuizEntity({
    required this.id,
    required this.userId,
    required this.courseName,
    required this.title,
    required this.questions,
    this.courseId,
    this.description,
    this.timeLimitMinutes,
    this.sourceType = QuizSourceType.manual,
    this.isSynced = false,
    this.createdAt,
  });

  final String id;
  final String userId;
  final String? courseId;
  final String courseName;
  final String title;
  final String? description;

  /// Null for untimed practice tests; positive minutes for timed examinations.
  final int? timeLimitMinutes;

  final QuizSourceType sourceType;
  final List<QuizQuestionEntity> questions;
  final bool isSynced;
  final DateTime? createdAt;

  bool get isTimed => timeLimitMinutes != null && timeLimitMinutes! > 0;

  QuizEntity copyWith({
    List<QuizQuestionEntity>? questions,
    bool? isSynced,
  }) {
    return QuizEntity(
      id: id,
      userId: userId,
      courseId: courseId,
      courseName: courseName,
      title: title,
      description: description,
      timeLimitMinutes: timeLimitMinutes,
      sourceType: sourceType,
      questions: questions ?? this.questions,
      isSynced: isSynced ?? this.isSynced,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson({bool includeQuestions = true}) {
    final String? desc = description?.trim();
    return <String, dynamic>{
      'id': id,
      'user_id': userId,
      'course_id': (courseId != null && courseId!.trim().isNotEmpty)
          ? courseId
          : null,
      'course_name': courseName.trim(),
      'title': title.trim(),
      'description': (desc != null && desc.isNotEmpty) ? desc : null,
      'time_limit_minutes': timeLimitMinutes,
      'source_type': sourceType.dbValue,
      'is_synced': isSynced,
      if (createdAt != null) 'created_at': createdAt!.toUtc().toIso8601String(),
      if (includeQuestions)
        'questions': questions.map((QuizQuestionEntity q) => q.toJson()).toList(),
    };
  }

  factory QuizEntity.fromJson(
    Map<String, dynamic> json, {
    List<QuizQuestionEntity>? externalQuestions,
    bool? syncedOverride,
  }) {
    final List<QuizQuestionEntity> parsedQuestions =
        externalQuestions ??
        ((json['questions'] as List<dynamic>?) ?? const <dynamic>[])
            .map(
              (dynamic q) =>
                  QuizQuestionEntity.fromJson(q as Map<String, dynamic>),
            )
            .toList();

    parsedQuestions.sort(
      (QuizQuestionEntity a, QuizQuestionEntity b) =>
          a.sortOrder.compareTo(b.sortOrder),
    );

    return QuizEntity(
      id: json['id'] as String,
      userId: (json['user_id'] as String?) ?? 'local',
      courseId: json['course_id'] as String?,
      courseName: (json['course_name'] as String?) ?? 'General',
      title: (json['title'] as String?) ?? '',
      description: json['description'] as String?,
      timeLimitMinutes: (json['time_limit_minutes'] as num?)?.toInt(),
      sourceType: QuizSourceType.fromValue(
        (json['source_type'] as String?) ?? 'manual',
      ),
      questions: parsedQuestions,
      isSynced: syncedOverride ?? ((json['is_synced'] as bool?) ?? false),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)?.toLocal()
          : null,
    );
  }
}

/// Completed quiz or timed examination attempt mapped to `public.quiz_attempts`.
class QuizAttemptEntity {
  const QuizAttemptEntity({
    required this.id,
    required this.quizId,
    required this.userId,
    required this.quizTitle,
    required this.courseName,
    required this.totalQuestions,
    required this.correctAnswers,
    required this.durationSeconds,
    required this.selectedAnswers,
    required this.completedAt,
    this.timedOut = false,
    this.isSynced = false,
  });

  final String id;
  final String quizId;
  final String userId;
  final String quizTitle;
  final String courseName;
  final int totalQuestions;
  final int correctAnswers;
  final int durationSeconds;
  final bool timedOut;

  /// Question ID -> chosen option index (`-1` when left unanswered).
  final Map<String, int> selectedAnswers;
  final DateTime completedAt;
  final bool isSynced;

  double get scorePercentage =>
      totalQuestions > 0 ? (correctAnswers / totalQuestions) * 100.0 : 0.0;

  QuizAttemptEntity copyWith({bool? isSynced}) {
    return QuizAttemptEntity(
      id: id,
      userId: userId,
      quizId: quizId,
      quizTitle: quizTitle,
      courseName: courseName,
      totalQuestions: totalQuestions,
      correctAnswers: correctAnswers,
      durationSeconds: durationSeconds,
      timedOut: timedOut,
      selectedAnswers: selectedAnswers,
      completedAt: completedAt,
      isSynced: isSynced ?? this.isSynced,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'quiz_id': quizId,
      'user_id': userId,
      'quiz_title': quizTitle,
      'course_name': courseName,
      'total_questions': totalQuestions,
      'correct_answers': correctAnswers,
      'duration_seconds': durationSeconds,
      'timed_out': timedOut,
      'selected_answers': selectedAnswers,
      'completed_at': completedAt.toUtc().toIso8601String(),
      'is_synced': isSynced,
    };
  }

  factory QuizAttemptEntity.fromJson(
    Map<String, dynamic> json, {
    bool? syncedOverride,
  }) {
    final Map<String, dynamic> rawMap =
        (json['selected_answers'] as Map<String, dynamic>?) ??
        const <String, dynamic>{};
    return QuizAttemptEntity(
      id: json['id'] as String,
      quizId: json['quiz_id'] as String,
      userId: (json['user_id'] as String?) ?? 'local',
      quizTitle: (json['quiz_title'] as String?) ?? '',
      courseName: (json['course_name'] as String?) ?? 'General',
      totalQuestions: (json['total_questions'] as num).toInt(),
      correctAnswers: (json['correct_answers'] as num).toInt(),
      durationSeconds: (json['duration_seconds'] as num?)?.toInt() ?? 0,
      timedOut: (json['timed_out'] as bool?) ?? false,
      selectedAnswers: <String, int>{
        for (final MapEntry<String, dynamic> entry in rawMap.entries)
          entry.key: (entry.value as num).toInt(),
      },
      completedAt: DateTime.parse(json['completed_at'] as String).toLocal(),
      isSynced: syncedOverride ?? ((json['is_synced'] as bool?) ?? false),
    );
  }
}

/// Pure grading helper computing exact score and wrong-answer diagnostics.
abstract final class QuizGrader {
  static ({int correctAnswers, List<QuizQuestionEntity> wrongQuestions})
  evaluate({
    required QuizEntity quiz,
    required Map<String, int> selectedAnswers,
  }) {
    int correct = 0;
    final List<QuizQuestionEntity> wrong = <QuizQuestionEntity>[];
    for (final QuizQuestionEntity question in quiz.questions) {
      final int? chosen = selectedAnswers[question.id];
      if (chosen != null && chosen == question.correctOptionIndex) {
        correct += 1;
      } else {
        wrong.add(question);
      }
    }
    return (correctAnswers: correct, wrongQuestions: wrong);
  }
}

/// Aggregated examination performance & progress chart series.
class ExamPerformanceSummary {
  const ExamPerformanceSummary({
    required this.totalAttempts,
    required this.averageScorePercentage,
    required this.bestScorePercentage,
    required this.recentScoresChronological,
  });

  factory ExamPerformanceSummary.fromAttempts(
    List<QuizAttemptEntity> attemptsNewestFirst,
  ) {
    if (attemptsNewestFirst.isEmpty) {
      return const ExamPerformanceSummary(
        totalAttempts: 0,
        averageScorePercentage: null,
        bestScorePercentage: null,
        recentScoresChronological: <double>[],
      );
    }

    double sum = 0;
    double best = 0;
    for (final QuizAttemptEntity a in attemptsNewestFirst) {
      final double pct = a.scorePercentage;
      sum += pct;
      if (pct > best) {
        best = pct;
      }
    }

    final List<double> recent = attemptsNewestFirst
        .take(8)
        .map((QuizAttemptEntity a) => a.scorePercentage)
        .toList()
        .reversed
        .toList();

    return ExamPerformanceSummary(
      totalAttempts: attemptsNewestFirst.length,
      averageScorePercentage: sum / attemptsNewestFirst.length,
      bestScorePercentage: best,
      recentScoresChronological: recent,
    );
  }

  final int totalAttempts;
  final double? averageScorePercentage;
  final double? bestScorePercentage;
  final List<double> recentScoresChronological;
}
