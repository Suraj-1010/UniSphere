/// Coursework assignment or scheduled examination deadline mapped to
/// `public.assignments`.
class AssignmentEntity {
  const AssignmentEntity({
    required this.id,
    required this.userId,
    required this.courseId,
    required this.courseName,
    required this.title,
    required this.dueDate,
    this.description,
    this.isCompleted = false,
    this.isExam = false,
    this.completedAt,
    this.isSynced = false,
  });

  final String id;
  final String userId;
  final String courseId;
  final String courseName;
  final String title;
  final String? description;
  final DateTime dueDate;
  final bool isCompleted;
  final bool isExam;
  final DateTime? completedAt;
  final bool isSynced;

  bool isOverdueAt(DateTime reference) =>
      !isCompleted && dueDate.isBefore(reference);

  AssignmentEntity copyWith({
    String? courseId,
    String? courseName,
    String? title,
    String? description,
    DateTime? dueDate,
    bool? isCompleted,
    bool? isExam,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    bool? isSynced,
  }) {
    return AssignmentEntity(
      id: id,
      userId: userId,
      courseId: courseId ?? this.courseId,
      courseName: courseName ?? this.courseName,
      title: title ?? this.title,
      description: description ?? this.description,
      dueDate: dueDate ?? this.dueDate,
      isCompleted: isCompleted ?? this.isCompleted,
      isExam: isExam ?? this.isExam,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      isSynced: isSynced ?? this.isSynced,
    );
  }

  Map<String, dynamic> toJson() {
    final String? desc = description?.trim();
    return <String, dynamic>{
      'id': id,
      'user_id': userId,
      'course_id': courseId,
      'course_name': courseName.trim(),
      'title': title.trim(),
      'description': (desc != null && desc.isNotEmpty) ? desc : null,
      'due_date': dueDate.toUtc().toIso8601String(),
      'is_completed': isCompleted,
      'is_exam': isExam,
      'completed_at': completedAt?.toUtc().toIso8601String(),
      'is_synced': isSynced,
    };
  }

  factory AssignmentEntity.fromJson(
    Map<String, dynamic> json, {
    bool? syncedOverride,
  }) {
    return AssignmentEntity(
      id: json['id'] as String,
      userId: (json['user_id'] as String?) ?? 'local',
      courseId: json['course_id'] as String,
      courseName: (json['course_name'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      description: json['description'] as String?,
      dueDate: DateTime.parse(json['due_date'] as String).toLocal(),
      isCompleted: (json['is_completed'] as bool?) ?? false,
      isExam: (json['is_exam'] as bool?) ?? false,
      completedAt: json['completed_at'] != null
          ? DateTime.tryParse(json['completed_at'] as String)?.toLocal()
          : null,
      isSynced: syncedOverride ?? ((json['is_synced'] as bool?) ?? false),
    );
  }
}
