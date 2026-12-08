import 'package:unisphere/features/academic/domain/entities/assignment_entity.dart';
import 'package:unisphere/features/academic/domain/entities/attendance_entity.dart';
import 'package:unisphere/features/academic/domain/entities/class_schedule_entity.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';

/// Repository contract for Module 3: Academic Management (`courses`,
/// `schedules`, `assignments`, and `attendance`).
abstract interface class AcademicRepository {
  bool get isCloudBacked;

  String get activeUserId;

  // Courses
  Future<List<CourseEntity>> fetchCourses();
  Future<CourseEntity> saveCourse(CourseEntity course);
  Future<void> deleteCourse(String courseId);

  // Class Timetable
  Future<List<ClassScheduleEntity>> fetchSchedules();
  Future<ClassScheduleEntity> saveSchedule(ClassScheduleEntity schedule);
  Future<void> deleteSchedule(String scheduleId);

  // Assignments & Deadlines
  Future<List<AssignmentEntity>> fetchAssignments();
  Future<AssignmentEntity> saveAssignment(AssignmentEntity assignment);
  Future<void> deleteAssignment(String assignmentId);

  // Attendance Tracker
  Future<List<AttendanceRecordEntity>> fetchAttendanceRecords();
  Future<AttendanceRecordEntity> saveAttendanceRecord(
    AttendanceRecordEntity record,
  );
  Future<void> deleteAttendanceRecord(String recordId);
}
