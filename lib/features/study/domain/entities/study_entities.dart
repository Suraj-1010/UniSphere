/// Digital study note entity mapped to `public.notes`.
class StudyNoteEntity {
  const StudyNoteEntity({
    required this.id,
    required this.userId,
    required this.subjectName,
    required this.title,
    required this.content,
    this.courseId,
    this.isPinned = false,
    this.isSynced = false,
    required this.updatedAt,
    this.createdAt,
  });

  final String id;
  final String userId;
  final String? courseId;
  final String subjectName;
  final String title;
  final String content;
  final bool isPinned;
  final bool isSynced;
  final DateTime updatedAt;
  final DateTime? createdAt;

  StudyNoteEntity copyWith({
    String? courseId,
    bool clearCourseId = false,
    String? subjectName,
    String? title,
    String? content,
    bool? isPinned,
    bool? isSynced,
    DateTime? updatedAt,
  }) {
    return StudyNoteEntity(
      id: id,
      userId: userId,
      courseId: clearCourseId ? null : (courseId ?? this.courseId),
      subjectName: subjectName ?? this.subjectName,
      title: title ?? this.title,
      content: content ?? this.content,
      isPinned: isPinned ?? this.isPinned,
      isSynced: isSynced ?? this.isSynced,
      updatedAt: updatedAt ?? this.updatedAt,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'user_id': userId,
      'course_id': (courseId != null && courseId!.trim().isNotEmpty)
          ? courseId
          : null,
      'subject_name': subjectName.trim(),
      'title': title.trim(),
      'content': content,
      'is_pinned': isPinned,
      'is_synced': isSynced,
      'updated_at': updatedAt.toUtc().toIso8601String(),
      if (createdAt != null) 'created_at': createdAt!.toUtc().toIso8601String(),
    };
  }

  factory StudyNoteEntity.fromJson(
    Map<String, dynamic> json, {
    bool? syncedOverride,
  }) {
    return StudyNoteEntity(
      id: json['id'] as String,
      userId: (json['user_id'] as String?) ?? 'local',
      courseId: json['course_id'] as String?,
      subjectName: (json['subject_name'] as String?) ?? 'General',
      title: (json['title'] as String?) ?? '',
      content: (json['content'] as String?) ?? '',
      isPinned: (json['is_pinned'] as bool?) ?? false,
      isSynced: syncedOverride ?? ((json['is_synced'] as bool?) ?? false),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String).toLocal()
          : DateTime.now(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)?.toLocal()
          : null,
    );
  }
}

enum StudySessionType {
  pomodoro,
  deepWork,
  manual;

  String get dbValue => switch (this) {
        StudySessionType.pomodoro => 'pomodoro',
        StudySessionType.deepWork => 'deep_work',
        StudySessionType.manual => 'manual',
      };

  String get label => switch (this) {
        StudySessionType.pomodoro => 'Pomodoro',
        StudySessionType.deepWork => 'Deep Work',
        StudySessionType.manual => 'Manual Log',
      };

  static StudySessionType fromValue(String raw) {
    return switch (raw) {
      'deep_work' => StudySessionType.deepWork,
      'manual' => StudySessionType.manual,
      _ => StudySessionType.pomodoro,
    };
  }
}

/// Completed focus or Pomodoro session mapped to `public.study_sessions`.
class StudySessionEntity {
  const StudySessionEntity({
    required this.id,
    required this.userId,
    required this.subjectName,
    required this.durationMinutes,
    required this.completedAt,
    this.courseId,
    this.sessionType = StudySessionType.pomodoro,
    this.startedAt,
    this.isSynced = false,
  });

  final String id;
  final String userId;
  final String? courseId;
  final String subjectName;
  final int durationMinutes;
  final StudySessionType sessionType;
  final DateTime? startedAt;
  final DateTime completedAt;
  final bool isSynced;

  StudySessionEntity copyWith({bool? isSynced}) {
    return StudySessionEntity(
      id: id,
      userId: userId,
      courseId: courseId,
      subjectName: subjectName,
      durationMinutes: durationMinutes,
      sessionType: sessionType,
      startedAt: startedAt,
      completedAt: completedAt,
      isSynced: isSynced ?? this.isSynced,
    );
  }

  Map<String, dynamic> toJson() {
    final DateTime resolvedStart =
        startedAt ?? completedAt.subtract(Duration(minutes: durationMinutes));
    return <String, dynamic>{
      'id': id,
      'user_id': userId,
      'course_id': (courseId != null && courseId!.trim().isNotEmpty)
          ? courseId
          : null,
      'subject_name': subjectName.trim(),
      'duration_minutes': durationMinutes,
      'session_type': sessionType.dbValue,
      'started_at': resolvedStart.toUtc().toIso8601String(),
      'completed_at': completedAt.toUtc().toIso8601String(),
      'is_synced': isSynced,
    };
  }

  factory StudySessionEntity.fromJson(
    Map<String, dynamic> json, {
    bool? syncedOverride,
  }) {
    return StudySessionEntity(
      id: json['id'] as String,
      userId: (json['user_id'] as String?) ?? 'local',
      courseId: json['course_id'] as String?,
      subjectName: (json['subject_name'] as String?) ?? 'General Study',
      durationMinutes: (json['duration_minutes'] as num).toInt(),
      sessionType: StudySessionType.fromValue(
        (json['session_type'] as String?) ?? 'pomodoro',
      ),
      startedAt: json['started_at'] != null
          ? DateTime.tryParse(json['started_at'] as String)?.toLocal()
          : null,
      completedAt: DateTime.parse(json['completed_at'] as String).toLocal(),
      isSynced: syncedOverride ?? ((json['is_synced'] as bool?) ?? false),
    );
  }
}

/// Active recall flashcard mapped to `public.flashcards`.
class FlashcardEntity {
  const FlashcardEntity({
    required this.id,
    required this.userId,
    required this.deckName,
    required this.frontText,
    required this.backText,
    this.courseId,
    this.masteryLevel = 0,
    this.lastReviewedAt,
    this.isSynced = false,
  });

  final String id;
  final String userId;
  final String? courseId;
  final String deckName;
  final String frontText;
  final String backText;

  /// `0` = New, `1` = Reviewing, `2` = Mastered.
  final int masteryLevel;
  final DateTime? lastReviewedAt;
  final bool isSynced;

  bool get isMastered => masteryLevel >= 2;

  FlashcardEntity copyWith({
    String? deckName,
    String? frontText,
    String? backText,
    int? masteryLevel,
    DateTime? lastReviewedAt,
    bool? isSynced,
  }) {
    return FlashcardEntity(
      id: id,
      userId: userId,
      courseId: courseId,
      deckName: deckName ?? this.deckName,
      frontText: frontText ?? this.frontText,
      backText: backText ?? this.backText,
      masteryLevel: masteryLevel ?? this.masteryLevel,
      lastReviewedAt: lastReviewedAt ?? this.lastReviewedAt,
      isSynced: isSynced ?? this.isSynced,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'user_id': userId,
      'course_id': (courseId != null && courseId!.trim().isNotEmpty)
          ? courseId
          : null,
      'deck_name': deckName.trim(),
      'front_text': frontText.trim(),
      'back_text': backText.trim(),
      'mastery_level': masteryLevel.clamp(0, 2),
      'last_reviewed_at': lastReviewedAt?.toUtc().toIso8601String(),
      'is_synced': isSynced,
    };
  }

  factory FlashcardEntity.fromJson(
    Map<String, dynamic> json, {
    bool? syncedOverride,
  }) {
    return FlashcardEntity(
      id: json['id'] as String,
      userId: (json['user_id'] as String?) ?? 'local',
      courseId: json['course_id'] as String?,
      deckName: (json['deck_name'] as String?) ?? 'Default Deck',
      frontText: (json['front_text'] as String?) ?? '',
      backText: (json['back_text'] as String?) ?? '',
      masteryLevel: (json['mastery_level'] as num?)?.toInt() ?? 0,
      lastReviewedAt: json['last_reviewed_at'] != null
          ? DateTime.tryParse(json['last_reviewed_at'] as String)?.toLocal()
          : null,
      isSynced: syncedOverride ?? ((json['is_synced'] as bool?) ?? false),
    );
  }
}

/// Local or planned daily study task in the Study Planner.
class StudyPlanTask {
  const StudyPlanTask({
    required this.id,
    required this.title,
    required this.subjectName,
    required this.targetMinutes,
    this.isCompleted = false,
  });

  final String id;
  final String title;
  final String subjectName;
  final int targetMinutes;
  final bool isCompleted;

  StudyPlanTask copyWith({bool? isCompleted}) {
    return StudyPlanTask(
      id: id,
      title: title,
      subjectName: subjectName,
      targetMinutes: targetMinutes,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'subject_name': subjectName,
        'target_minutes': targetMinutes,
        'is_completed': isCompleted,
      };

  factory StudyPlanTask.fromJson(Map<String, dynamic> json) {
    return StudyPlanTask(
      id: json['id'] as String,
      title: (json['title'] as String?) ?? '',
      subjectName: (json['subject_name'] as String?) ?? 'General',
      targetMinutes: (json['target_minutes'] as num?)?.toInt() ?? 30,
      isCompleted: (json['is_completed'] as bool?) ?? false,
    );
  }
}

/// Computed daily and 7-day rolling study analytics.
class StudyAnalyticsSummary {
  const StudyAnalyticsSummary({
    required this.todayMinutes,
    required this.weekTotalMinutes,
    required this.totalSessionsCount,
    required this.lastSevenDaysMinutes,
  });

  factory StudyAnalyticsSummary.compute(
    Iterable<StudySessionEntity> sessions, {
    DateTime? referenceNow,
  }) {
    final DateTime now = referenceNow ?? DateTime.now();
    final DateTime todayStart = DateTime(now.year, now.month, now.day);
    final DateTime weekStart = todayStart.subtract(const Duration(days: 6));

    final List<int> buckets = List<int>.filled(7, 0);
    int todayTotal = 0;
    int weekTotal = 0;
    int count = 0;

    for (final StudySessionEntity s in sessions) {
      count += 1;
      final DateTime day = DateTime(
        s.completedAt.year,
        s.completedAt.month,
        s.completedAt.day,
      );
      if (day == todayStart) {
        todayTotal += s.durationMinutes;
      }
      final int diffDays = day.difference(weekStart).inDays;
      if (diffDays >= 0 && diffDays < 7) {
        buckets[diffDays] += s.durationMinutes;
        weekTotal += s.durationMinutes;
      }
    }

    return StudyAnalyticsSummary(
      todayMinutes: todayTotal,
      weekTotalMinutes: weekTotal,
      totalSessionsCount: count,
      lastSevenDaysMinutes: buckets,
    );
  }

  final int todayMinutes;
  final int weekTotalMinutes;
  final int totalSessionsCount;

  /// Ordered oldest -> newest (`index 6` is Today).
  final List<int> lastSevenDaysMinutes;
}
