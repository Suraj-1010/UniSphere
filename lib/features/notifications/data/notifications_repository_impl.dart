import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:unisphere/features/notifications/domain/entities/notification_entities.dart';
import 'package:unisphere/features/notifications/domain/notifications_repository.dart';

const String _enabledCatsKey = 'unisphere.notifications.enabled_categories';

/// Cloud-backed [NotificationsRepository] persisting `public.notifications`.
class SupabaseNotificationsRepository implements NotificationsRepository {
  const SupabaseNotificationsRepository({
    required this.client,
    required this.prefs,
    required this.activeUserId,
  });

  final SupabaseClient client;
  final SharedPreferences prefs;

  @override
  final String activeUserId;

  @override
  Future<List<NotificationItemEntity>> fetchNotifications() async {
    final List<Map<String, dynamic>> rows = await client
        .from('notifications')
        .select()
        .eq('user_id', activeUserId)
        .order('created_at', ascending: false)
        .limit(80);
    return rows.map(NotificationItemEntity.fromJson).toList();
  }

  @override
  Future<NotificationItemEntity> createNotification(
    NotificationItemEntity notification,
  ) async {
    final Map<String, dynamic> saved = await client
        .from('notifications')
        .upsert(notification.toJson()..['user_id'] = activeUserId)
        .select()
        .single();
    return NotificationItemEntity.fromJson(saved);
  }

  @override
  Future<void> markRead(String notificationId) async {
    await client
        .from('notifications')
        .update(<String, dynamic>{'is_read': true})
        .eq('id', notificationId)
        .eq('user_id', activeUserId);
  }

  @override
  Future<void> markAllRead() async {
    await client
        .from('notifications')
        .update(<String, dynamic>{'is_read': true})
        .eq('user_id', activeUserId)
        .eq('is_read', false);
  }

  @override
  Set<NotificationCategory> loadEnabledCategories() =>
      _loadCategoriesFromPrefs(prefs);

  @override
  Future<void> saveEnabledCategories(
    Set<NotificationCategory> categories,
  ) async {
    await _saveCategoriesToPrefs(prefs, categories);
  }
}

/// Local-persistence [NotificationsRepository] backed by [SharedPreferences].
class LocalNotificationsRepository implements NotificationsRepository {
  const LocalNotificationsRepository(this._prefs);

  final SharedPreferences _prefs;
  static const String _itemsKey = 'unisphere.local.notifications.items';

  @override
  String get activeUserId => 'local';

  @override
  Future<List<NotificationItemEntity>> fetchNotifications() async {
    final String? raw = _prefs.getString(_itemsKey);
    if (raw == null || raw.isEmpty) {
      return <NotificationItemEntity>[];
    }
    final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
    final List<NotificationItemEntity> items = list
        .map(
          (dynamic e) =>
              NotificationItemEntity.fromJson(e as Map<String, dynamic>),
        )
        .toList();
    items.sort(
      (NotificationItemEntity a, NotificationItemEntity b) =>
          b.createdAt.compareTo(a.createdAt),
    );
    return items;
  }

  @override
  Future<NotificationItemEntity> createNotification(
    NotificationItemEntity notification,
  ) async {
    final List<NotificationItemEntity> current = await fetchNotifications();
    final int idx = current.indexWhere((n) => n.id == notification.id);
    if (idx >= 0) {
      return current[idx];
    }
    current.insert(0, notification);
    await _prefs.setString(
      _itemsKey,
      jsonEncode(current.map((e) => e.toJson()).toList()),
    );
    return notification;
  }

  @override
  Future<void> markRead(String notificationId) async {
    final List<NotificationItemEntity> current = await fetchNotifications();
    final int idx = current.indexWhere((n) => n.id == notificationId);
    if (idx >= 0) {
      current[idx] = current[idx].copyWith(isRead: true);
      await _prefs.setString(
        _itemsKey,
        jsonEncode(current.map((e) => e.toJson()).toList()),
      );
    }
  }

  @override
  Future<void> markAllRead() async {
    final List<NotificationItemEntity> current = await fetchNotifications();
    final List<NotificationItemEntity> updated = current
        .map((NotificationItemEntity n) => n.copyWith(isRead: true))
        .toList();
    await _prefs.setString(
      _itemsKey,
      jsonEncode(updated.map((e) => e.toJson()).toList()),
    );
  }

  @override
  Set<NotificationCategory> loadEnabledCategories() =>
      _loadCategoriesFromPrefs(_prefs);

  @override
  Future<void> saveEnabledCategories(
    Set<NotificationCategory> categories,
  ) async {
    await _saveCategoriesToPrefs(_prefs, categories);
  }
}

Set<NotificationCategory> _loadCategoriesFromPrefs(SharedPreferences prefs) {
  final List<String>? saved = prefs.getStringList(_enabledCatsKey);
  if (saved == null) {
    return NotificationCategory.values.toSet();
  }
  return saved.map(NotificationCategory.fromDb).toSet();
}

Future<void> _saveCategoriesToPrefs(
  SharedPreferences prefs,
  Set<NotificationCategory> categories,
) async {
  await prefs.setStringList(
    _enabledCatsKey,
    categories.map((NotificationCategory c) => c.dbValue).toList(),
  );
}
