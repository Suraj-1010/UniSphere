import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/services/supabase_service.dart';
import 'package:unisphere/features/academic/data/academic_repository_impl.dart';
import 'package:unisphere/features/academic/domain/academic_repository.dart';
import 'package:unisphere/features/academic/domain/entities/assignment_entity.dart';
import 'package:unisphere/features/academic/domain/entities/attendance_entity.dart';
import 'package:unisphere/features/academic/domain/entities/class_schedule_entity.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';
import 'package:unisphere/features/authentication/domain/entities/auth_user_entity.dart';
import 'package:unisphere/features/authentication/presentation/providers/auth_providers.dart';

/// Selects cloud PostgreSQL persistence when authenticated, or local device
/// storage (`isSynced: false`) when working offline/signed out.
final Provider<AcademicRepository> academicRepositoryProvider =
    Provider<AcademicRepository>((Ref ref) {
  final SharedPreferences prefs = ref
      .watch(preferencesServiceProvider)
      .sharedPreferences;
  final SupabaseClient? client = ref.watch(supabaseClientProvider);
  final AuthSessionUser? user = ref.watch(currentAuthUserProvider);

  if (client != null && user != null) {
    return SupabaseAcademicRepository(
      client: client,
      prefs: prefs,
      activeUserId: user.id,
    );
  }
  return LocalAcademicRepository(prefs);
});

// ---------------------------------------------------------------------------
// Courses Notifier
// ---------------------------------------------------------------------------
class CoursesNotifier extends AsyncNotifier<List<CourseEntity>> {
  @override
  Future<List<CourseEntity>> build() {
    return ref.watch(academicRepositoryProvider).fetchCourses();
  }

  Future<CourseEntity> saveCourse(CourseEntity course) async {
    final AcademicRepository repo = ref.read(academicRepositoryProvider);
    final CourseEntity saved = await repo.saveCourse(course);
    ref.invalidateSelf();
    ref.invalidate(schedulesProvider);
    ref.invalidate(assignmentsProvider);
    ref.invalidate(attendanceProvider);
    await future;
    return saved;
  }

  Future<void> deleteCourse(String courseId) async {
    final AcademicRepository repo = ref.read(academicRepositoryProvider);
    await repo.deleteCourse(courseId);
    ref.invalidateSelf();
    ref.invalidate(schedulesProvider);
    ref.invalidate(assignmentsProvider);
    ref.invalidate(attendanceProvider);
    await future;
  }
}

final AsyncNotifierProvider<CoursesNotifier, List<CourseEntity>>
coursesProvider = AsyncNotifierProvider<CoursesNotifier, List<CourseEntity>>(
  CoursesNotifier.new,
);

// ---------------------------------------------------------------------------
// Weekly Class Schedules Notifier
// ---------------------------------------------------------------------------
class SchedulesNotifier extends AsyncNotifier<List<ClassScheduleEntity>> {
  @override
  Future<List<ClassScheduleEntity>> build() {
    return ref.watch(academicRepositoryProvider).fetchSchedules();
  }

  Future<ClassScheduleEntity> saveSchedule(ClassScheduleEntity schedule) async {
    final ClassScheduleEntity saved = await ref
        .read(academicRepositoryProvider)
        .saveSchedule(schedule);
    ref.invalidateSelf();
    await future;
    return saved;
  }

  Future<void> deleteSchedule(String scheduleId) async {
    await ref.read(academicRepositoryProvider).deleteSchedule(scheduleId);
    ref.invalidateSelf();
    await future;
  }
}

final AsyncNotifierProvider<SchedulesNotifier, List<ClassScheduleEntity>>
schedulesProvider =
    AsyncNotifierProvider<SchedulesNotifier, List<ClassScheduleEntity>>(
      SchedulesNotifier.new,
    );

// ---------------------------------------------------------------------------
// Assignments & Assessments Notifier
// ---------------------------------------------------------------------------
class AssignmentsNotifier extends AsyncNotifier<List<AssignmentEntity>> {
  @override
  Future<List<AssignmentEntity>> build() {
    return ref.watch(academicRepositoryProvider).fetchAssignments();
  }

  Future<AssignmentEntity> saveAssignment(AssignmentEntity assignment) async {
    final AssignmentEntity saved = await ref
        .read(academicRepositoryProvider)
        .saveAssignment(assignment);
    ref.invalidateSelf();
    await future;
    return saved;
  }

  Future<void> toggleCompleted(AssignmentEntity assignment) async {
    final bool nextCompleted = !assignment.isCompleted;
    final AssignmentEntity updated = assignment.copyWith(
      isCompleted: nextCompleted,
      completedAt: nextCompleted ? DateTime.now() : null,
      clearCompletedAt: !nextCompleted,
    );
    await saveAssignment(updated);
  }

  Future<void> deleteAssignment(String assignmentId) async {
    await ref.read(academicRepositoryProvider).deleteAssignment(assignmentId);
    ref.invalidateSelf();
    await future;
  }
}

final AsyncNotifierProvider<AssignmentsNotifier, List<AssignmentEntity>>
assignmentsProvider =
    AsyncNotifierProvider<AssignmentsNotifier, List<AssignmentEntity>>(
      AssignmentsNotifier.new,
    );

// ---------------------------------------------------------------------------
// Attendance Records Notifier & Computed Statistics
// ---------------------------------------------------------------------------
class AttendanceNotifier extends AsyncNotifier<List<AttendanceRecordEntity>> {
  @override
  Future<List<AttendanceRecordEntity>> build() {
    return ref.watch(academicRepositoryProvider).fetchAttendanceRecords();
  }

  Future<AttendanceRecordEntity> saveRecord(
    AttendanceRecordEntity record,
  ) async {
    final AttendanceRecordEntity saved = await ref
        .read(academicRepositoryProvider)
        .saveAttendanceRecord(record);
    ref.invalidateSelf();
    await future;
    return saved;
  }

  Future<void> deleteRecord(String recordId) async {
    await ref.read(academicRepositoryProvider).deleteAttendanceRecord(recordId);
    ref.invalidateSelf();
    await future;
  }
}

final AsyncNotifierProvider<AttendanceNotifier, List<AttendanceRecordEntity>>
attendanceProvider =
    AsyncNotifierProvider<AttendanceNotifier, List<AttendanceRecordEntity>>(
      AttendanceNotifier.new,
    );

final Provider<AttendanceStatistics> overallAttendanceStatsProvider =
    Provider<AttendanceStatistics>((Ref ref) {
  final List<AttendanceRecordEntity> records =
      ref.watch(attendanceProvider).value ?? const <AttendanceRecordEntity>[];
  return AttendanceStatistics.fromRecords(records);
});

final courseAttendanceStatsProvider =
    Provider.family<AttendanceStatistics, String>((Ref ref, String courseId) {
      final List<AttendanceRecordEntity> records =
          ref.watch(attendanceProvider).value ??
          const <AttendanceRecordEntity>[];
      return AttendanceStatistics.fromRecords(
        records.where((AttendanceRecordEntity r) => r.courseId == courseId),
      );
    });
