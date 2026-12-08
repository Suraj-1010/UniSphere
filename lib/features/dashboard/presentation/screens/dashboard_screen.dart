import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/widgets/unisphere_error_state.dart';
import 'package:unisphere/core/widgets/unisphere_loading_indicator.dart';
import 'package:unisphere/features/dashboard/domain/entities/dashboard_overview.dart';
import 'package:unisphere/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:unisphere/features/dashboard/presentation/widgets/backend_status_banner.dart';
import 'package:unisphere/features/dashboard/presentation/widgets/dashboard_greeting_header.dart';
import 'package:unisphere/features/dashboard/presentation/widgets/quick_access_grid.dart';
import 'package:unisphere/features/dashboard/presentation/widgets/study_and_attendance_row.dart';
import 'package:unisphere/features/dashboard/presentation/widgets/today_schedule_card.dart';
import 'package:unisphere/features/dashboard/presentation/widgets/upcoming_deadlines_card.dart';
import 'package:unisphere/features/dashboard/presentation/widgets/wallet_snapshot_card.dart';

/// Primary Home tab displaying the personalized UniSphere Student Dashboard.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<DashboardOverview> dashboardAsync = ref.watch(
      dashboardOverviewProvider,
    );

    return Scaffold(
      body: SafeArea(
        child: dashboardAsync.when(
          loading: () => const UniSphereLoadingIndicator(
            message: 'Preparing your student workspace...',
          ),
          error: (Object error, StackTrace stackTrace) => UniSphereErrorState(
            title: 'Could not load dashboard',
            message: error.toString(),
            onRetry: () =>
                ref.read(dashboardOverviewProvider.notifier).refresh(),
          ),
          data: (DashboardOverview overview) {
            return RefreshIndicator(
              onRefresh: () =>
                  ref.read(dashboardOverviewProvider.notifier).refresh(),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: ResponsiveLayout.maxContentWidth,
                  ),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: ResponsiveLayout.horizontalPagePadding(context)
                        .add(
                          const EdgeInsets.only(
                            top: AppSpacing.md,
                            bottom: AppSpacing.xxl,
                          ),
                        ),
                    children: <Widget>[
                      DashboardGreetingHeader(overview: overview),
                      const SizedBox(height: AppSpacing.md),
                      BackendStatusBanner(
                        isBackendConnected: overview.isBackendConnected,
                        isAuthenticated: overview.isAuthenticated,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      const QuickAccessGrid(),
                      const SizedBox(height: AppSpacing.lg),
                      StudyAndAttendanceRow(overview: overview),
                      const SizedBox(height: AppSpacing.lg),
                      TodayScheduleCard(classes: overview.todaysClasses),
                      const SizedBox(height: AppSpacing.lg),
                      UpcomingDeadlinesCard(
                        assignments: overview.upcomingAssignments,
                        examinations: overview.upcomingExaminations,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      WalletSnapshotCard(overview: overview),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
