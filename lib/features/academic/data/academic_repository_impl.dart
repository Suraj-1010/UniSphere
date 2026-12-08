import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/features/academic/domain/academic_repository.dart';
import 'package:unisphere/features/academic/domain/entities/assignment_entity.dart';
import 'package:unisphere/features/academic/domain/entities/attendance_entity.dart';
import 'package:unisphere/features/academic/domain/entities/class_schedule_entity.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';

/// Cloud-backed [AcademicRepository] persisting to Supabase PostgreSQL with RLS
/// while mirroring snapshots locally for fast startup and offline visibility.
class SupabaseAcademicRepository implements AcademicRepository {
  const SupabaseAcademicRepository({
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

  String get _coursesCacheKey => 'unisphere.cache.$activeUserId.courses';
  String get _schedulesCacheKey => 'unisphere.cache.$activeUserId.schedules';
  String get _assignmentsCacheKey =>
      'unisphere.cache.$activeUserId.assignments';
  String get _attendanceCacheKey => 'unisphere.cache.$activeUserId.attendance';

  @override
  Future<List<CourseEntity>> fetchCourses() async {
    try {
      final List<Map<String, dynamic>> rows = await client
          .from('courses')
          .select()
          .eq('user_id', activeUserId)
          .order('name', ascending: true);

      final List<CourseEntity> items = rows
          .map(
            (Map<String, dynamic> r) =>
                CourseEntity.fromJson(r, syncedOverride: true),
          )
          .toList();
      await _writeJsonCache(_coursesCacheKey, items.map((e) => e.toJson()));
      return items;
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not load courses (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<CourseEntity> saveCourse(CourseEntity course) async {
    _validateCourse(course);
    try {
      final Map<String, dynamic> payload = course
          .copyWith(isSynced: true)
          .toJson()
        ..remove('is_synced')
        ..['user_id'] = activeUserId;

      final Map<String, dynamic> saved = await client
          .from('courses')
          .upsert(payload)
          .select()
          .single();

      return CourseEntity.fromJson(saved, syncedOverride: true);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not save course (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<void> deleteCourse(String courseId) async {
    try {
      await client
          .from('courses')
          .delete()
          .eq('id', courseId)
          .eq('user_id', activeUserId);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not delete course (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<List<ClassScheduleEntity>> fetchSchedules() async {
    try {
      final List<Map<String, dynamic>> rows = await client
          .from('schedules')
          .select()
          .eq('user_id', activeUserId)
          .order('day_of_week', ascending: true)
          .order('start_minutes', ascending: true);

      final List<ClassScheduleEntity> items = rows
          .map(
            (Map<String, dynamic> r) =>
                ClassScheduleEntity.fromJson(r, syncedOverride: true),
          )
          .toList();
      await _writeJsonCache(_schedulesCacheKey, items.map((e) => e.toJson()));
      return items;
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not load class schedule (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<ClassScheduleEntity> saveSchedule(ClassScheduleEntity schedule) async {
    _validateSchedule(schedule);
    try {
      final Map<String, dynamic> payload = schedule
          .copyWith(isSynced: true)
          .toJson()
        ..remove('is_synced')
        ..['user_id'] = activeUserId;

      final Map<String, dynamic> saved = await client
          .from('schedules')
          .upsert(payload)
          .select()
          .single();

      return ClassScheduleEntity.fromJson(saved, syncedOverride: true);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not save class slot (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<void> deleteSchedule(String scheduleId) async {
    try {
      await client
          .from('schedules')
          .delete()
          .eq('id', scheduleId)
          .eq('user_id', activeUserId);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not delete class slot (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<List<AssignmentEntity>> fetchAssignments() async {
    try {
      final List<Map<String, dynamic>> rows = await client
          .from('assignments')
          .select()
          .eq('user_id', activeUserId)
          .order('is_completed', ascending: true)
          .order('due_date', ascending: true);

      final List<AssignmentEntity> items = rows
          .map(
            (Map<String, dynamic> r) =>
                AssignmentEntity.fromJson(r, syncedOverride: true),
          )
          .toList();
      await _writeJsonCache(_assignmentsCacheKey, items.map((e) => e.toJson()));
      return items;
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not load assignments (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<AssignmentEntity> saveAssignment(AssignmentEntity assignment) async {
    try {
      final Map<String, dynamic> payload = assignment
          .copyWith(isSynced: true)
          .toJson()
        ..remove('is_synced')
        ..['user_id'] = activeUserId;

      final Map<String, dynamic> saved = await client
          .from('assignments')
          .upsert(payload)
          .select()
          .single();

      return AssignmentEntity.fromJson(saved, syncedOverride: true);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not save assignment (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<void> deleteAssignment(String assignmentId) async {
    try {
      await client
          .from('assignments')
          .delete()
          .eq('id', assignmentId)
          .eq('user_id', activeUserId);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not delete assignment (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<List<AttendanceRecordEntity>> fetchAttendanceRecords() async {
    try {
      final List<Map<String, dynamic>> rows = await client
          .from('attendance')
          .select()
          .eq('user_id', activeUserId)
          .order('session_date', ascending: false);

      final List<AttendanceRecordEntity> items = rows
          .map(
            (Map<String, dynamic> r) =>
                AttendanceRecordEntity.fromJson(r, syncedOverride: true),
          )
          .toList();
      await _writeJsonCache(_attendanceCacheKey, items.map((e) => e.toJson()));
      return items;
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not load attendance history (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<AttendanceRecordEntity> saveAttendanceRecord(
    AttendanceRecordEntity record,
  ) async {
    try {
      final Map<String, dynamic> payload = record
          .copyWith(isSynced: true)
          .toJson()
        ..remove('is_synced')
        ..['user_id'] = activeUserId;

      final Map<String, dynamic> saved = await client
          .from('attendance')
          .upsert(payload)
          .select()
          .single();

      return AttendanceRecordEntity.fromJson(saved, syncedOverride: true);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not save attendance record (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<void> deleteAttendanceRecord(String recordId) async {
    try {
      await client
          .from('attendance')
          .delete()
          .eq('id', recordId)
          .eq('user_id', activeUserId);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not delete attendance record (${e.message}).',
        cause: e,
      );
    }
  }

  Future<void> _writeJsonCache(
    String key,
    Iterable<Map<String, dynamic>> items,
  ) async {
    await prefs.setString(key, jsonEncode(items.toList()));
  }
}

/// Local-persistence [AcademicRepository] backed by [SharedPreferences] when
/// operating without a cloud Supabase session. Marks records `isSynced: false`
/// and enforces relational cascade integrity when deleting a course.
class LocalAcademicRepository implements AcademicRepository {
  const LocalAcademicRepository(this._prefs);

  final SharedPreferences _prefs;

  static const String _coursesKey = 'unisphere.local.academic.courses';
  static const String _schedulesKey = 'unisphere.local.academic.schedules';
  static const String _assignmentsKey = 'unisphere.local.academic.assignments';
  static const String _attendanceKey = 'unisphere.local.academic.attendance';

  @override
  bool get isCloudBacked => false;

  @override
  String get activeUserId => 'local';

  @override
  Future<List<CourseEntity>> fetchCourses() async {
    final List<CourseEntity> list = _readList(_coursesKey, (
      Map<String, dynamic> map,
    ) {
      return CourseEntity.fromJson(map, syncedOverride: false);
    });
    list.sort(
      (CourseEntity a, CourseEntity b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return list;
  }

  @override
  Future<CourseEntity> saveCourse(CourseEntity course) async {
    _validateCourse(course);
    final CourseEntity stored = course.copyWith(isSynced: false);
    final List<CourseEntity> current = await fetchCourses();
    final int existingIndex = current.indexWhere((c) => c.id == stored.id);
    if (existingIndex >= 0) {
      current[existingIndex] = stored;
    } else {
      current.add(stored);
    }
    await _writeList(_coursesKey, current.map((e) => e.toJson()).toList());

    // Keep denormalized courseName synchronized across child records on rename
    await _propagateCourseRename(stored.id, stored.name);
    return stored;
  }

  @override
  Future<void> deleteCourse(String courseId) async {
    final List<CourseEntity> courses = await fetchCourses();
    courses.removeWhere((CourseEntity c) => c.id == courseId);
    await _writeList(_coursesKey, courses.map((e) => e.toJson()).toList());

    // Enforce ON DELETE CASCADE locally
    final List<ClassScheduleEntity> schedules = await fetchSchedules();
    schedules.removeWhere((ClassScheduleEntity s) => s.courseId == courseId);
    await _writeList(_schedulesKey, schedules.map((e) => e.toJson()).toList());

    final List<AssignmentEntity> assignments = await fetchAssignments();
    assignments.removeWhere((AssignmentEntity a) => a.courseId == courseId);
    await _writeList(
      _assignmentsKey,
      assignments.map((e) => e.toJson()).toList(),
    );

    final List<AttendanceRecordEntity> attendance =
        await fetchAttendanceRecords();
    attendance.removeWhere(
      (AttendanceRecordEntity r) => r.courseId == courseId,
    );
    await _writeList(
      _attendanceKey,
      attendance.map((e) => e.toJson()).toList(),
    );
  }

  @override
  Future<List<ClassScheduleEntity>> fetchSchedules() async {
    final List<ClassScheduleEntity> list = _readList(_schedulesKey, (
      Map<String, dynamic> map,
    ) {
      return ClassScheduleEntity.fromJson(map, syncedOverride: false);
    });
    list.sort((ClassScheduleEntity a, ClassScheduleEntity b) {
      final int dayCompare = a.dayOfWeek.compareTo(b.dayOfWeek);
      if (dayCompare != 0) {
        return dayCompare;
      }
      return a.startMinutes.compareTo(b.startMinutes);
    });
    return list;
  }

  @override
  Future<ClassScheduleEntity> saveSchedule(ClassScheduleEntity schedule) async {
    _validateSchedule(schedule);
    final ClassScheduleEntity stored = schedule.copyWith(isSynced: false);
    final List<ClassScheduleEntity> current = await fetchSchedules();
    final int idx = current.indexWhere((s) => s.id == stored.id);
    if (idx >= 0) {
      current[idx] = stored;
    } else {
      current.add(stored);
    }
    await _writeList(_schedulesKey, current.map((e) => e.toJson()).toList());
    return stored;
  }

  @override
  Future<void> deleteSchedule(String scheduleId) async {
    final List<ClassScheduleEntity> current = await fetchSchedules();
    current.removeWhere((ClassScheduleEntity s) => s.id == scheduleId);
    await _writeList(_schedulesKey, current.map((e) => e.toJson()).toList());
  }

  @override
  Future<List<AssignmentEntity>> fetchAssignments() async {
    final List<AssignmentEntity> list = _readList(_assignmentsKey, (
      Map<String, dynamic> map,
    ) {
      return AssignmentEntity.fromJson(map, syncedOverride: false);
    });
    list.sort((AssignmentEntity a, AssignmentEntity b) {
      if (a.isCompleted != b.isCompleted) {
        return a.isCompleted ? 1 : -1;
      }
      return a.dueDate.compareTo(b.dueDate);
    });
    return list;
  }

  @override
  Future<AssignmentEntity> saveAssignment(AssignmentEntity assignment) async {
    final AssignmentEntity stored = assignment.copyWith(isSynced: false);
    final List<AssignmentEntity> current = await fetchAssignments();
    final int idx = current.indexWhere((a) => a.id == stored.id);
    if (idx >= 0) {
      current[idx] = stored;
    } else {
      current.add(stored);
    }
    await _writeList(_assignmentsKey, current.map((e) => e.toJson()).toList());
    return stored;
  }

  @override
  Future<void> deleteAssignment(String assignmentId) async {
    final List<AssignmentEntity> current = await fetchAssignments();
    current.removeWhere((AssignmentEntity a) => a.id == assignmentId);
    await _writeList(_assignmentsKey, current.map((e) => e.toJson()).toList());
  }

  @override
  Future<List<AttendanceRecordEntity>> fetchAttendanceRecords() async {
    final List<AttendanceRecordEntity> list = _readList(_attendanceKey, (
      Map<String, dynamic> map,
    ) {
      return AttendanceRecordEntity.fromJson(map, syncedOverride: false);
    });
    list.sort(
      (AttendanceRecordEntity a, AttendanceRecordEntity b) =>
          b.sessionDate.compareTo(a.sessionDate),
    );
    return list;
  }

  @override
  Future<AttendanceRecordEntity> saveAttendanceRecord(
    AttendanceRecordEntity record,
  ) async {
    final AttendanceRecordEntity stored = record.copyWith(isSynced: false);
    final List<AttendanceRecordEntity> current = await fetchAttendanceRecords();
    final int idx = current.indexWhere((r) => r.id == stored.id);
    if (idx >= 0) {
      current[idx] = stored;
    } else {
      current.add(stored);
    }
    await _writeList(_attendanceKey, current.map((e) => e.toJson()).toList());
    return stored;
  }

  @override
  Future<void> deleteAttendanceRecord(String recordId) async {
    final List<AttendanceRecordEntity> current = await fetchAttendanceRecords();
    current.removeWhere((AttendanceRecordEntity r) => r.id == recordId);
    await _writeList(_attendanceKey, current.map((e) => e.toJson()).toList());
  }

  Future<void> _propagateCourseRename(String courseId, String newName) async {
    final List<ClassScheduleEntity> schedules = await fetchSchedules();
    bool schedulesUpdated = false;
    for (int i = 0; i < schedules.length; i++) {
      if (schedules[i].courseId == courseId &&
          schedules[i].courseName != newName) {
        schedules[i] = schedules[i].copyWith(courseName: newName);
        schedulesUpdated = true;
      }
    }
    if (schedulesUpdated) {
      await _writeList(
        _schedulesKey,
        schedules.map((e) => e.toJson()).toList(),
      );
    }

    final List<AssignmentEntity> assignments = await fetchAssignments();
    bool assignmentsUpdated = false;
    for (int i = 0; i < assignments.length; i++) {
      if (assignments[i].courseId == courseId &&
          assignments[i].courseName != newName) {
        assignments[i] = assignments[i].copyWith(courseName: newName);
        assignmentsUpdated = true;
      }
    }
    if (assignmentsUpdated) {
      await _writeList(
        _assignmentsKey,
        assignments.map((e) => e.toJson()).toList(),
      );
    }

    final List<AttendanceRecordEntity> attendance =
        await fetchAttendanceRecords();
    bool attendanceUpdated = false;
    for (int i = 0; i < attendance.length; i++) {
      if (attendance[i].courseId == courseId &&
          attendance[i].courseName != newName) {
        attendance[i] = attendance[i].copyWith(courseName: newName);
        attendanceUpdated = true;
      }
    }
    if (attendanceUpdated) {
      await _writeList(
        _attendanceKey,
        attendance.map((e) => e.toJson()).toList(),
      );
    }
  }

  List<T> _readList<T>(
    String key,
    T Function(Map<String, dynamic> map) parser,
  ) {
    final String? raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) {
      return <T>[];
    }
    final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((dynamic item) => parser(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> _writeList(
    String key,
    List<Map<String, dynamic>> items,
  ) async {
    await _prefs.setString(key, jsonEncode(items));
  }
}

void _validateCourse(CourseEntity course) {
  if (course.credits < 0 || course.credits > 30) {
    throw const AppException(
      code: 'invalid_credits',
      message: 'Course credits must be between 0 and 30.',
    );
  }
}

void _validateSchedule(ClassScheduleEntity schedule) {
  if (schedule.dayOfWeek < 1 || schedule.dayOfWeek > 7) {
    throw const AppException(
      code: 'invalid_weekday',
      message: 'Day of week must be between Monday and Sunday.',
    );
  }
  if (schedule.endMinutes <= schedule.startMinutes) {
    throw const AppException(
      code: 'invalid_time_range',
      message: 'Class end time must be after start time.',
    );
  }
}
