import 'package:unisphere/features/notifications/domain/entities/notification_entities.dart';

/// Repository contract for Module 8 / Phase 8: Notifications & Preferences.
abstract interface class NotificationsRepository {
  String get activeUserId;

  Future<List<NotificationItemEntity>> fetchNotifications();
  Future<NotificationItemEntity> createNotification(
    NotificationItemEntity notification,
  );
  Future<void> markRead(String notificationId);
  Future<void> markAllRead();

  Set<NotificationCategory> loadEnabledCategories();
  Future<void> saveEnabledCategories(Set<NotificationCategory> categories);
}
