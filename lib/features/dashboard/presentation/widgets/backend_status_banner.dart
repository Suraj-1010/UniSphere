import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/services/offline_sync_service.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';

/// Displays live connectivity, offline unsynced record count, and cloud sync
/// status on the Student Dashboard.
class BackendStatusBanner extends ConsumerWidget {
  const BackendStatusBanner({
    required this.isBackendConnected,
    this.isAuthenticated = false,
    super.key,
  });

  final bool isBackendConnected;
  final bool isAuthenticated;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final OfflineSyncState syncState = ref.watch(offlineSyncProvider);
    final TextTheme textTheme = Theme.of(context).textTheme;

    final Color accent = !syncState.isOnline
        ? AppColors.warning
        : (isAuthenticated
              ? AppColors.success
              : (isBackendConnected ? AppColors.primaryIndigo : AppColors.info));

    final String badgeLabel = !syncState.isOnline
        ? 'Offline Mode (${syncState.unsyncedCount} cached)'
        : (isAuthenticated
              ? (syncState.unsyncedCount == 0
                    ? 'All Records Synced'
                    : '${syncState.unsyncedCount} Pending Sync')
              : '${syncState.unsyncedCount} Local Records');

    final String bodyCopy = !syncState.isOnline
        ? 'Offline cache active for notes, schedules, study sessions, and expenses. Changes sync automatically when internet returns.'
        : (isAuthenticated
              ? 'Cloud sync & PostgreSQL Row Level Security active across all UniSphere modules.'
              : 'All 10 UniSphere modules active on-device. Sign in with Supabase credentials anytime to sync cached records across devices.');

    return UniSphereCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      borderColor: accent.withValues(alpha: 0.35),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            !syncState.isOnline
                ? Icons.cloud_off_rounded
                : (isAuthenticated
                      ? Icons.cloud_done_outlined
                      : Icons.offline_pin_outlined),
            color: accent,
            size: 22,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xxs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      'UniSphere Workspace Status',
                      style: textTheme.titleSmall,
                    ),
                    StatusBadge(
                      label: badgeLabel,
                      color: accent,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(bodyCopy, style: textTheme.bodySmall),
              ],
            ),
          ),
          if (isAuthenticated && syncState.isOnline && syncState.unsyncedCount > 0)
            IconButton(
              tooltip: 'Sync pending records now',
              onPressed: syncState.isSyncing
                  ? null
                  : () => ref
                        .read(offlineSyncProvider.notifier)
                        .synchronizePendingChanges(),
              icon: const Icon(Icons.sync_rounded),
            ),
        ],
      ),
    );
  }
}
