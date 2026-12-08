import 'package:unisphere/features/dashboard/domain/entities/dashboard_overview.dart';

/// Contract for aggregating personalized student dashboard data.
abstract interface class DashboardRepository {
  Future<DashboardOverview> fetchDashboardOverview();
}
