import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/app/theme/theme_controller.dart';
import 'package:unisphere/core/constants/app_constants.dart';
import 'package:unisphere/core/services/offline_sync_service.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/features/profile/presentation/providers/user_preferences_provider.dart';
import 'package:unisphere/shared/models/currency_option.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';

/// Working Settings screen persisting Light/Dark/System theme mode, preferred
/// wallet currency, and daily study target locally via SharedPreferences.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeMode currentThemeMode = ref.watch(themeModeProvider);
    final UserPreferencesState prefs = ref.watch(userPreferencesProvider);
    final OfflineSyncState syncState = ref.watch(offlineSyncProvider);
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: ResponsiveLayout.maxContentWidth,
            ),
            child: ListView(
              padding: ResponsiveLayout.horizontalPagePadding(context).add(
                const EdgeInsets.only(
                  top: AppSpacing.sm,
                  bottom: AppSpacing.xxl,
                ),
              ),
              children: <Widget>[
                Text('Appearance', style: textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                UniSphereCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Theme Mode', style: textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        'Choose Light, Dark, or follow your device system setting.',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<ThemeMode>(
                          segments: const <ButtonSegment<ThemeMode>>[
                            ButtonSegment<ThemeMode>(
                              value: ThemeMode.system,
                              icon: Icon(Icons.brightness_auto_outlined),
                              label: Text('System'),
                            ),
                            ButtonSegment<ThemeMode>(
                              value: ThemeMode.light,
                              icon: Icon(Icons.light_mode_outlined),
                              label: Text('Light'),
                            ),
                            ButtonSegment<ThemeMode>(
                              value: ThemeMode.dark,
                              icon: Icon(Icons.dark_mode_outlined),
                              label: Text('Dark'),
                            ),
                          ],
                          selected: <ThemeMode>{currentThemeMode},
                          onSelectionChanged: (Set<ThemeMode> selection) {
                            ref
                                .read(themeModeProvider.notifier)
                                .setThemeMode(selection.first);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Student Wallet Preferences', style: textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                UniSphereCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Preferred Currency', style: textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        'Used across your personal expense tracker and budget summaries.',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: prefs.currencyCode,
                        items: CurrencyOption.supported.map((
                          CurrencyOption option,
                        ) {
                          return DropdownMenuItem<String>(
                            value: option.code,
                            child: Text(
                              '${option.code} (${option.symbol}) — ${option.name}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: (String? code) {
                          if (code != null) {
                            ref
                                .read(userPreferencesProvider.notifier)
                                .updateCurrency(code);
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Study Goals', style: textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                UniSphereCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Daily Study Target', style: textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        'Updates your Dashboard daily study progress bar immediately.',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: AppConstants.studyGoalPresetsMinutes.map((
                          int minutes,
                        ) {
                          return ChoiceChip(
                            label: Text(
                              DateTimeFormatter.formatMinutesDuration(minutes),
                            ),
                            selected: prefs.dailyStudyGoalMinutes == minutes,
                            onSelected: (_) {
                              ref
                                  .read(userPreferencesProvider.notifier)
                                  .updateDailyStudyGoal(minutes);
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Offline Storage & Cloud Sync',
                  style: textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                UniSphereCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              'Local Cache & Conflict Guard',
                              style: textTheme.titleMedium,
                            ),
                          ),
                          StatusBadge(
                            label: syncState.isOnline ? 'Online' : 'Offline',
                            color: syncState.isOnline
                                ? AppColors.success
                                : AppColors.warning,
                            icon: syncState.isOnline
                                ? Icons.cloud_done_outlined
                                : Icons.cloud_off_outlined,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        'Notes, class schedules, study sessions, and offline expenses remain available offline. When reconnected, updates resolve conflicts using Last-Write-Wins timestamps.',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Pending local records: ${syncState.unsyncedCount}',
                        style: textTheme.labelLarge,
                      ),
                      if (syncState.lastSyncedAt != null) ...<Widget>[
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          'Last sync check: ${DateTimeFormatter.formatShortDateTime(syncState.lastSyncedAt!)}',
                          style: textTheme.bodySmall,
                        ),
                      ],
                      if (syncState.lastError != null) ...<Widget>[
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          syncState.lastError!,
                          style: textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      UniSphereButton(
                        label: syncState.isSyncing
                            ? 'Syncing...'
                            : 'Sync Pending Records',
                        icon: Icons.sync_rounded,
                        isLoading: syncState.isSyncing,
                        variant: UniSphereButtonVariant.secondary,
                        onPressed: () async {
                          final int count = await ref
                              .read(offlineSyncProvider.notifier)
                              .synchronizePendingChanges();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  count > 0
                                      ? 'Synchronized $count pending record(s) to cloud.'
                                      : 'Local cache verified (${syncState.unsyncedCount} local-only item(s) retained until cloud sign-in).',
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                UniSphereCard(
                  child: Row(
                    children: <Widget>[
                      const Icon(Icons.info_outline_rounded),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          '${AppConstants.appName} v${AppConstants.appVersion} • Material 3 Cross-Platform Build',
                          style: textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
