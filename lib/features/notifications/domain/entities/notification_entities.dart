import 'package:flutter/material.dart';

/// All 7 required student notification categories (`public.notifications`).
enum NotificationCategory {
  assignments('assignments', 'Upcoming Assignments', Icons.assignment_outlined),
  examinations('examinations', 'Examination Reminders', Icons.quiz_outlined),
  classes('classes', 'Class Reminders', Icons.schedule_rounded),
  studyGoals('study_goals', 'Study Goals', Icons.timer_outlined),
  skillExchange('skill_exchange', 'Skill Exchange Requests', Icons.handshake_outlined),
  marketplace('marketplace', 'Marketplace Messages', Icons.storefront_outlined),
  community('community', 'Community Interactions', Icons.forum_outlined);

  const NotificationCategory(this.dbValue, this.label, this.icon);

  final String dbValue;
  final String label;
  final IconData icon;

  static NotificationCategory fromDb(String raw) {
    for (final NotificationCategory c in NotificationCategory.values) {
      if (c.dbValue == raw) {
        return c;
      }
    }
    return NotificationCategory.assignments;
  }
}

class NotificationItemEntity {
  const NotificationItemEntity({
    required this.id,
    required this.userId,
    required this.category,
    required this.title,
    required this.body,
    required this.createdAt,
    this.targetRoute,
    this.isRead = false,
  });

  final String id;
  final String userId;
  final NotificationCategory category;
  final String title;
  final String body;
  final String? targetRoute;
  final bool isRead;
  final DateTime createdAt;

  NotificationItemEntity copyWith({bool? isRead}) {
    return NotificationItemEntity(
      id: id,
      userId: userId,
      category: category,
      title: title,
      body: body,
      targetRoute: targetRoute,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'user_id': userId,
        'category': category.dbValue,
        'title': title,
        'body': body,
        'target_route': targetRoute,
        'is_read': isRead,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  factory NotificationItemEntity.fromJson(Map<String, dynamic> json) {
    return NotificationItemEntity(
      id: json['id'] as String,
      userId: (json['user_id'] as String?) ?? 'local',
      category: NotificationCategory.fromDb(
        (json['category'] as String?) ?? 'assignments',
      ),
      title: (json['title'] as String?) ?? '',
      body: (json['body'] as String?) ?? '',
      targetRoute: json['target_route'] as String?,
      isRead: (json['is_read'] as bool?) ?? false,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    );
  }
}

class NotificationPreferencesState {
  const NotificationPreferencesState({
    required this.enabledCategories,
    required this.osPermissionGranted,
  });

  final Set<NotificationCategory> enabledCategories;
  final bool osPermissionGranted;

  bool isEnabled(NotificationCategory cat) => enabledCategories.contains(cat);

  NotificationPreferencesState copyWith({
    Set<NotificationCategory>? enabledCategories,
    bool? osPermissionGranted,
  }) {
    return NotificationPreferencesState(
      enabledCategories: enabledCategories ?? this.enabledCategories,
      osPermissionGranted: osPermissionGranted ?? this.osPermissionGranted,
    );
  }
}
