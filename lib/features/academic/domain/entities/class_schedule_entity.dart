/// Weekly recurring class schedule slot mapped to `public.schedules`.
class ClassScheduleEntity {
  const ClassScheduleEntity({
    required this.id,
    required this.userId,
    required this.courseId,
    required this.courseName,
    required this.professorName,
    required this.classroom,
    required this.dayOfWeek,
    required this.startMinutes,
    required this.endMinutes,
    this.isSynced = false,
  });

  final String id;
  final String userId;
  final String courseId;
  final String courseName;
  final String professorName;
  final String classroom;

  /// ISO-8601 weekday: 1 = Monday ... 7 = Sunday (matches `DateTime.weekday`).
  final int dayOfWeek;

  /// Minutes elapsed since 00:00 (`0..1439`).
  final int startMinutes;

  /// Minutes elapsed since 00:00 (`1..1440`), strictly greater than [startMinutes].
  final int endMinutes;

  final bool isSynced;

  static const List<String> weekdayNames = <String>[
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static const List<String> shortWeekdayNames = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  String get dayName => weekdayNames[(dayOfWeek - 1).clamp(0, 6)];
  String get shortDayName => shortWeekdayNames[(dayOfWeek - 1).clamp(0, 6)];

  String get startTimeLabel => formatMinutesOfDay(startMinutes);
  String get endTimeLabel => formatMinutesOfDay(endMinutes);
  String get formattedTimeRange => '$startTimeLabel – $endTimeLabel';

  static String formatMinutesOfDay(int totalMinutes) {
    final int clamped = totalMinutes.clamp(0, 1440);
    final int hour24 = (clamped ~/ 60) % 24;
    final int minute = clamped % 60;
    final String period = hour24 >= 12 ? 'PM' : 'AM';
    final int hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final String minuteStr = minute.toString().padLeft(2, '0');
    return '$hour12:$minuteStr $period';
  }

  ClassScheduleEntity copyWith({
    String? courseId,
    String? courseName,
    String? professorName,
    String? classroom,
    int? dayOfWeek,
    int? startMinutes,
    int? endMinutes,
    bool? isSynced,
  }) {
    return ClassScheduleEntity(
      id: id,
      userId: userId,
      courseId: courseId ?? this.courseId,
      courseName: courseName ?? this.courseName,
      professorName: professorName ?? this.professorName,
      classroom: classroom ?? this.classroom,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      startMinutes: startMinutes ?? this.startMinutes,
      endMinutes: endMinutes ?? this.endMinutes,
      isSynced: isSynced ?? this.isSynced,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'user_id': userId,
      'course_id': courseId,
      'course_name': courseName.trim(),
      'professor_name': professorName.trim(),
      'classroom': classroom.trim(),
      'day_of_week': dayOfWeek,
      'start_minutes': startMinutes,
      'end_minutes': endMinutes,
      'is_synced': isSynced,
    };
  }

  factory ClassScheduleEntity.fromJson(
    Map<String, dynamic> json, {
    bool? syncedOverride,
  }) {
    return ClassScheduleEntity(
      id: json['id'] as String,
      userId: (json['user_id'] as String?) ?? 'local',
      courseId: json['course_id'] as String,
      courseName: (json['course_name'] as String?) ?? '',
      professorName: (json['professor_name'] as String?) ?? '',
      classroom: (json['classroom'] as String?) ?? '',
      dayOfWeek: (json['day_of_week'] as num).toInt(),
      startMinutes: (json['start_minutes'] as num).toInt(),
      endMinutes: (json['end_minutes'] as num).toInt(),
      isSynced: syncedOverride ?? ((json['is_synced'] as bool?) ?? false),
    );
  }
}
