import 'package:unisphere/features/academic/domain/entities/assignment_entity.dart';
import 'package:unisphere/features/academic/domain/entities/attendance_entity.dart';
import 'package:unisphere/features/academic/domain/entities/class_schedule_entity.dart';
import 'package:unisphere/features/authentication/domain/entities/auth_user_entity.dart';
import 'package:unisphere/features/dashboard/domain/entities/dashboard_overview.dart';
import 'package:unisphere/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:unisphere/features/profile/domain/entities/student_profile.dart';
import 'package:unisphere/features/wallet/domain/entities/wallet_entities.dart';

/// Aggregates live student profile, schedule, assignment, exam, and attendance
/// data for the personalized Student Dashboard.
class DashboardRepositoryImpl implements DashboardRepository {
  const DashboardRepositoryImpl({
    required this.isBackendConfigured,
    this.authUser,
    this.studentProfile,
    this.schedules = const <ClassScheduleEntity>[],
    this.assignments = const <AssignmentEntity>[],
    this.attendanceStats = const AttendanceStatistics(
      presentCount: 0,
      lateCount: 0,
      absentCount: 0,
    ),
    this.todayStudyMinutesCompleted = 0,
    this.monthlySpentTotal = 0,
    this.monthlyBudgetLimit,
    this.expenses = const <ExpenseEntity>[],
    this.unreadNotificationCount = 0,
    this.referenceDate,
  });

  final bool isBackendConfigured;
  final AuthSessionUser? authUser;
  final StudentProfile? studentProfile;
  final List<ClassScheduleEntity> schedules;
  final List<AssignmentEntity> assignments;
  final AttendanceStatistics attendanceStats;
  final int todayStudyMinutesCompleted;
  final double monthlySpentTotal;
  final double? monthlyBudgetLimit;
  final List<ExpenseEntity> expenses;
  final int unreadNotificationCount;
  final DateTime? referenceDate;

  @override
  Future<DashboardOverview> fetchDashboardOverview() async {
    final DateTime now = referenceDate ?? DateTime.now();
    final int todayWeekday = now.weekday;

    final String? resolvedName = _firstNonBlank(<String?>[
      studentProfile?.fullName,
      authUser?.fullNameMetadata,
    ]);

    final List<ClassScheduleEntity> todaysFiltered = schedules
        .where((ClassScheduleEntity s) => s.dayOfWeek == todayWeekday)
        .toList()
      ..sort(
        (ClassScheduleEntity a, ClassScheduleEntity b) =>
            a.startMinutes.compareTo(b.startMinutes),
      );

    final List<ScheduledClassSummary> todaysClasses = todaysFiltered.map((
      ClassScheduleEntity s,
    ) {
      return ScheduledClassSummary(
        id: s.id,
        courseName: s.courseName,
        professorName: s.professorName,
        classroom: s.classroom,
        startTimeLabel: s.startTimeLabel,
        endTimeLabel: s.endTimeLabel,
      );
    }).toList();

    final List<AssignmentEntity> pendingCoursework = assignments
        .where((AssignmentEntity a) => !a.isCompleted && !a.isExam)
        .toList()
      ..sort(
        (AssignmentEntity a, AssignmentEntity b) =>
            a.dueDate.compareTo(b.dueDate),
      );

    final List<AssignmentEntity> pendingExams = assignments
        .where((AssignmentEntity a) => !a.isCompleted && a.isExam)
        .toList()
      ..sort(
        (AssignmentEntity a, AssignmentEntity b) =>
            a.dueDate.compareTo(b.dueDate),
      );

    return DashboardOverview(
      isAuthenticated: authUser != null,
      isBackendConnected: isBackendConfigured,
      studentDisplayName: resolvedName,
      universityName: _firstNonBlank(<String?>[
        studentProfile?.universityName,
        authUser?.universityMetadata,
      ]),
      departmentAndCourse: studentProfile?.academicSummary,
      todaysClasses: todaysClasses,
      upcomingAssignments: pendingCoursework
          .take(5)
          .map(_mapDeadline)
          .toList(),
      upcomingExaminations: pendingExams.take(5).map(_mapDeadline).toList(),
      attendancePercentage: attendanceStats.percentage,
      todayStudyMinutesCompleted: todayStudyMinutesCompleted,
      monthlySpentTotal: monthlySpentTotal,
      monthlyBudgetLimit: monthlyBudgetLimit,
      recentExpenses: expenses.take(4).map((ExpenseEntity e) {
        return ExpenseSummaryItem(
          id: e.id,
          title: e.title,
          category: e.category.label,
          amount: e.amount,
          recordedAt: e.expenseDate,
        );
      }).toList(),
      unreadNotificationCount: unreadNotificationCount,
    );
  }

  AcademicDeadlineSummary _mapDeadline(AssignmentEntity item) {
    return AcademicDeadlineSummary(
      id: item.id,
      title: item.title,
      courseName: item.courseName,
      dueDate: item.dueDate,
      isExam: item.isExam,
    );
  }

  String? _firstNonBlank(List<String?> candidates) {
    for (final String? candidate in candidates) {
      if (candidate != null && candidate.trim().isNotEmpty) {
        return candidate.trim();
      }
    }
    return null;
  }
}
