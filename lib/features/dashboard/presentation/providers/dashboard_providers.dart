import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:unisphere/features/academic/domain/entities/assignment_entity.dart';
import 'package:unisphere/features/academic/domain/entities/attendance_entity.dart';
import 'package:unisphere/features/academic/domain/entities/class_schedule_entity.dart';
import 'package:unisphere/features/academic/presentation/providers/academic_providers.dart';
import 'package:unisphere/features/authentication/domain/entities/auth_user_entity.dart';
import 'package:unisphere/features/authentication/presentation/providers/auth_providers.dart';
import 'package:unisphere/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:unisphere/features/dashboard/domain/entities/dashboard_overview.dart';
import 'package:unisphere/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:unisphere/features/notifications/presentation/providers/notifications_providers.dart';
import 'package:unisphere/features/profile/domain/entities/student_profile.dart';
import 'package:unisphere/features/profile/presentation/providers/profile_providers.dart';
import 'package:unisphere/features/study/presentation/providers/study_providers.dart';
import 'package:unisphere/features/wallet/domain/entities/wallet_entities.dart';
import 'package:unisphere/features/wallet/presentation/providers/wallet_providers.dart';

final Provider<DashboardRepository> dashboardRepositoryProvider =
    Provider<DashboardRepository>((Ref ref) {
  final bool isConfigured = ref
      .watch(authRepositoryProvider)
      .isBackendConfigured;
  final AuthSessionUser? authUser = ref.watch(currentAuthUserProvider);
  final StudentProfile? profile = ref
      .watch(currentStudentProfileProvider)
      .value;
  final List<ClassScheduleEntity> schedules =
      ref.watch(schedulesProvider).value ?? const <ClassScheduleEntity>[];
  final List<AssignmentEntity> assignments =
      ref.watch(assignmentsProvider).value ?? const <AssignmentEntity>[];
  final AttendanceStatistics attendanceStats = ref.watch(
    overallAttendanceStatsProvider,
  );
  final int todayStudyMinutes = ref.watch(studyAnalyticsProvider).todayMinutes;
  final List<ExpenseEntity> expenses =
      ref.watch(expensesProvider).value ?? const <ExpenseEntity>[];
  final WalletReportSummary walletReport = ref.watch(
    walletReportSummaryProvider,
  );
  final int unreadCount = ref.watch(unreadNotificationCountProvider);

  return DashboardRepositoryImpl(
    isBackendConfigured: isConfigured,
    authUser: authUser,
    studentProfile: profile,
    schedules: schedules,
    assignments: assignments,
    attendanceStats: attendanceStats,
    todayStudyMinutesCompleted: todayStudyMinutes,
    monthlySpentTotal: walletReport.monthTotal,
    monthlyBudgetLimit: walletReport.monthBudget?.limitAmount,
    expenses: expenses,
    unreadNotificationCount: unreadCount,
  );
});

class DashboardOverviewNotifier extends AsyncNotifier<DashboardOverview> {
  @override
  Future<DashboardOverview> build() async {
    return ref.watch(dashboardRepositoryProvider).fetchDashboardOverview();
  }

  Future<void> refresh() async {
    state = const AsyncLoading<DashboardOverview>();
    state = await AsyncValue.guard(
      () => ref.read(dashboardRepositoryProvider).fetchDashboardOverview(),
    );
  }
}

final AsyncNotifierProvider<DashboardOverviewNotifier, DashboardOverview>
dashboardOverviewProvider =
    AsyncNotifierProvider<DashboardOverviewNotifier, DashboardOverview>(
      DashboardOverviewNotifier.new,
    );
