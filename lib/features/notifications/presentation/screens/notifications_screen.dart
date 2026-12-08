import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/features/notifications/domain/entities/notification_entities.dart';
import 'package:unisphere/features/notifications/presentation/providers/notifications_providers.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';

/// Phase 8 Notifications screen with Inbox alerts, smart reminder check, OS
/// permission request, and granular per-category notification switches.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<NotificationItemEntity> items =
        ref.watch(notificationsListProvider).value ??
        const <NotificationItemEntity>[];
    final int unread = ref.watch(unreadNotificationCountProvider);
    final NotificationPreferencesState prefs = ref.watch(
      notificationPreferencesProvider,
    );
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: <Widget>[
          if (unread > 0)
            TextButton(
              onPressed: () =>
                  ref.read(notificationsListProvider.notifier).markAllRead(),
              child: const Text('Mark All Read'),
            ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: <Tab>[
            Tab(text: 'Alerts ($unread unread)'),
            const Tab(text: 'Preferences'),
          ],
        ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: TabBarView(
              controller: _tabController,
              children: <Widget>[
                ListView(
                  padding: ResponsiveLayout.horizontalPagePadding(context).add(
                    const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  ),
                  children: <Widget>[
                    UniSphereButton(
                      label: 'Check Class & Deadline Reminders Now',
                      icon: Icons.notifications_active_outlined,
                      variant: UniSphereButtonVariant.secondary,
                      onPressed: () async {
                        final int count = await ref
                            .read(notificationsListProvider.notifier)
                            .generateSmartReminders();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                count > 0
                                    ? 'Generated $count upcoming reminder(s).'
                                    : 'No new reminders needed right now.',
                              ),
                            ),
                          );
                        }
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (items.isEmpty)
                      const UniSphereCard(
                        child: UniSphereEmptyState(
                          icon: Icons.notifications_none_rounded,
                          title: 'You are all caught up',
                          description:
                              'Class reminders, assignment alerts, exam countdowns, and social updates appear here.',
                          compact: true,
                        ),
                      )
                    else
                      ...items.map((NotificationItemEntity item) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: UniSphereCard(
                            borderColor: item.isRead
                                ? null
                                : AppColors.primaryIndigo.withValues(
                                    alpha: 0.5,
                                  ),
                            onTap: () async {
                              await ref
                                  .read(notificationsListProvider.notifier)
                                  .markRead(item.id);
                              if (context.mounted && item.targetRoute != null) {
                                await context.push(item.targetRoute!);
                              }
                            },
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Icon(
                                  item.category.icon,
                                  color: item.isRead
                                      ? null
                                      : AppColors.primaryIndigo,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        item.title,
                                        style: textTheme.titleSmall,
                                      ),
                                      Text(
                                        item.body,
                                        style: textTheme.bodySmall,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        DateTimeFormatter.formatShortDateTime(
                                          item.createdAt,
                                        ),
                                        style: textTheme.bodySmall?.copyWith(
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (!item.isRead)
                                  const StatusBadge(
                                    label: 'New',
                                    color: AppColors.primaryIndigo,
                                  ),
                              ],
                            ),
                          ),
                        );
                      }),
                  ],
                ),
                ListView(
                  padding: ResponsiveLayout.horizontalPagePadding(context).add(
                    const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  ),
                  children: <Widget>[
                    UniSphereCard(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text(
                            'Device Notification Permission',
                            style: textTheme.titleMedium,
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            'Allow Android 13+ and iOS local alerts so UniSphere can remind you before classes and deadlines.',
                            style: textTheme.bodySmall,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          UniSphereButton(
                            label: prefs.osPermissionGranted
                                ? 'OS Notifications Enabled'
                                : 'Enable OS Notifications',
                            icon: Icons.verified_user_outlined,
                            onPressed: () async {
                              await ref
                                  .read(
                                    notificationPreferencesProvider.notifier,
                                  )
                                  .requestSystemPermissions();
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    UniSphereCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: NotificationCategory.values.map((
                          NotificationCategory cat,
                        ) {
                          return SwitchListTile(
                            secondary: Icon(cat.icon),
                            title: Text(cat.label, style: textTheme.titleSmall),
                            value: prefs.isEnabled(cat),
                            onChanged: (_) => ref
                                .read(notificationPreferencesProvider.notifier)
                                .toggleCategory(cat),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
