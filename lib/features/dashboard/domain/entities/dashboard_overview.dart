/// Domain entities representing live student dashboard metrics.
///
/// In Phase 1 (before Supabase authentication in Phase 2), fields reflect an
/// honest unauthenticated/empty workspace rather than fabricated dummy records.
class ScheduledClassSummary {
  const ScheduledClassSummary({
    required this.id,
    required this.courseName,
    required this.professorName,
    required this.classroom,
    required this.startTimeLabel,
    required this.endTimeLabel,
  });

  final String id;
  final String courseName;
  final String professorName;
  final String classroom;
  final String startTimeLabel;
  final String endTimeLabel;
}

class AcademicDeadlineSummary {
  const AcademicDeadlineSummary({
    required this.id,
    required this.title,
    required this.courseName,
    required this.dueDate,
    required this.isExam,
  });

  final String id;
  final String title;
  final String courseName;
  final DateTime dueDate;
  final bool isExam;
}

class ExpenseSummaryItem {
  const ExpenseSummaryItem({
    required this.id,
    required this.title,
    required this.category,
    required this.amount,
    required this.recordedAt,
  });

  final String id;
  final String title;
  final String category;
  final double amount;
  final DateTime recordedAt;
}

class DashboardOverview {
  const DashboardOverview({
    required this.isAuthenticated,
    required this.isBackendConnected,
    required this.studentDisplayName,
    required this.universityName,
    required this.departmentAndCourse,
    required this.todaysClasses,
    required this.upcomingAssignments,
    required this.upcomingExaminations,
    required this.attendancePercentage,
    required this.todayStudyMinutesCompleted,
    required this.monthlySpentTotal,
    required this.monthlyBudgetLimit,
    required this.recentExpenses,
    required this.unreadNotificationCount,
  });

  final bool isAuthenticated;
  final bool isBackendConnected;
  final String? studentDisplayName;
  final String? universityName;
  final String? departmentAndCourse;
  final List<ScheduledClassSummary> todaysClasses;
  final List<AcademicDeadlineSummary> upcomingAssignments;
  final List<AcademicDeadlineSummary> upcomingExaminations;

  /// Null when no attendance records exist yet.
  final double? attendancePercentage;

  final int todayStudyMinutesCompleted;
  final double monthlySpentTotal;
  final double? monthlyBudgetLimit;
  final List<ExpenseSummaryItem> recentExpenses;
  final int unreadNotificationCount;
}
