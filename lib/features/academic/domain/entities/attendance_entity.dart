import 'package:intl/intl.dart';

enum AttendanceStatus {
  present,
  late,
  absent;

  String get label => switch (this) {
        AttendanceStatus.present => 'Present',
        AttendanceStatus.late => 'Late',
        AttendanceStatus.absent => 'Absent',
      };

  static AttendanceStatus fromValue(String raw) {
    return switch (raw.toLowerCase()) {
      'present' => AttendanceStatus.present,
      'late' => AttendanceStatus.late,
      _ => AttendanceStatus.absent,
    };
  }
}

/// Individual class attendance log mapped to `public.attendance`.
class AttendanceRecordEntity {
  const AttendanceRecordEntity({
    required this.id,
    required this.userId,
    required this.courseId,
    required this.courseName,
    required this.sessionDate,
    required this.status,
    this.note,
    this.isSynced = false,
  });

  final String id;
  final String userId;
  final String courseId;
  final String courseName;
  final DateTime sessionDate;
  final AttendanceStatus status;
  final String? note;
  final bool isSynced;

  String get formattedDate => DateFormat('MMM d, yyyy').format(sessionDate);

  AttendanceRecordEntity copyWith({
    String? courseId,
    String? courseName,
    DateTime? sessionDate,
    AttendanceStatus? status,
    String? note,
    bool? isSynced,
  }) {
    return AttendanceRecordEntity(
      id: id,
      userId: userId,
      courseId: courseId ?? this.courseId,
      courseName: courseName ?? this.courseName,
      sessionDate: sessionDate ?? this.sessionDate,
      status: status ?? this.status,
      note: note ?? this.note,
      isSynced: isSynced ?? this.isSynced,
    );
  }

  Map<String, dynamic> toJson() {
    final String dateIso =
        '${sessionDate.year.toString().padLeft(4, '0')}-${sessionDate.month.toString().padLeft(2, '0')}-${sessionDate.day.toString().padLeft(2, '0')}';
    final String? cleanNote = note?.trim();
    return <String, dynamic>{
      'id': id,
      'user_id': userId,
      'course_id': courseId,
      'course_name': courseName.trim(),
      'session_date': dateIso,
      'status': status.name,
      'note': (cleanNote != null && cleanNote.isNotEmpty) ? cleanNote : null,
      'is_synced': isSynced,
    };
  }

  factory AttendanceRecordEntity.fromJson(
    Map<String, dynamic> json, {
    bool? syncedOverride,
  }) {
    return AttendanceRecordEntity(
      id: json['id'] as String,
      userId: (json['user_id'] as String?) ?? 'local',
      courseId: json['course_id'] as String,
      courseName: (json['course_name'] as String?) ?? '',
      sessionDate: DateTime.parse(json['session_date'] as String),
      status: AttendanceStatus.fromValue((json['status'] as String?) ?? ''),
      note: json['note'] as String?,
      isSynced: syncedOverride ?? ((json['is_synced'] as bool?) ?? false),
    );
  }
}

/// Aggregated attendance statistics across all courses or a single course.
///
/// Formula: `((present + 0.5 * late) / totalSessions) * 100`.
class AttendanceStatistics {
  const AttendanceStatistics({
    required this.presentCount,
    required this.lateCount,
    required this.absentCount,
  });

  factory AttendanceStatistics.fromRecords(
    Iterable<AttendanceRecordEntity> records,
  ) {
    int present = 0;
    int late = 0;
    int absent = 0;
    for (final AttendanceRecordEntity record in records) {
      switch (record.status) {
        case AttendanceStatus.present:
          present += 1;
        case AttendanceStatus.late:
          late += 1;
        case AttendanceStatus.absent:
          absent += 1;
      }
    }
    return AttendanceStatistics(
      presentCount: present,
      lateCount: late,
      absentCount: absent,
    );
  }

  final int presentCount;
  final int lateCount;
  final int absentCount;

  int get totalSessions => presentCount + lateCount + absentCount;

  double? get percentage {
    if (totalSessions == 0) {
      return null;
    }
    final double weightedAttended = presentCount + (lateCount * 0.5);
    return (weightedAttended / totalSessions) * 100.0;
  }

  bool get isBelowMinimumThreshold {
    final double? pct = percentage;
    return pct != null && pct < 75.0;
  }
}
