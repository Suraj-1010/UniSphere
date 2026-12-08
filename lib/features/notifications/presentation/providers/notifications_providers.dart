import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/services/local_notification_service.dart';
import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/services/supabase_service.dart';
import 'package:unisphere/features/academic/domain/entities/assignment_entity.dart';
import 'package:unisphere/features/academic/domain/entities/class_schedule_entity.dart';
import 'package:unisphere/features/academic/presentation/providers/academic_providers.dart';
import 'package:unisphere/features/authentication/domain/entities/auth_user_entity.dart';
import 'package:unisphere/features/authentication/presentation/providers/auth_providers.dart';
import 'package:unisphere/features/notifications/data/notifications_repository_impl.dart';
import 'package:unisphere/features/notifications/domain/entities/notification_entities.dart';
import 'package:unisphere/features/notifications/domain/notifications_repository.dart';
import 'package:uuid/uuid.dart';

final Provider<NotificationsRepository> notificationsRepositoryProvider =
    Provider<NotificationsRepository>((Ref ref) {
  final SharedPreferences prefs = ref
      .watch(preferencesServiceProvider)
      .sharedPreferences;
  final SupabaseClient? client = ref.watch(supabaseClientProvider);
  final AuthSessionUser? user = ref.watch(currentAuthUserProvider);

  if (client != null && user != null) {
    return SupabaseNotificationsRepository(
      client: client,
      prefs: prefs,
      activeUserId: user.id,
    );
  }
  return LocalNotificationsRepository(prefs);
});

class NotificationPreferencesNotifier
    extends Notifier<NotificationPreferencesState> {
  @override
  NotificationPreferencesState build() {
    final Set<NotificationCategory> enabled = ref
        .watch(notificationsRepositoryProvider)
        .loadEnabledCategories();
    return NotificationPreferencesState(
      enabledCategories: enabled,
      osPermissionGranted: false,
    );
  }

  Future<void> toggleCategory(NotificationCategory category) async {
    final Set<NotificationCategory> next = Set<NotificationCategory>.from(
      state.enabledCategories,
    );
    if (next.contains(category)) {
      next.remove(category);
    } else {
      next.add(category);
    }
    state = state.copyWith(enabledCategories: next);
    await ref
        .read(notificationsRepositoryProvider)
        .saveEnabledCategories(next);
  }

  Future<bool> requestSystemPermissions() async {
    final bool granted = await ref
        .read(localNotificationServiceProvider)
        .requestPermissions();
    state = state.copyWith(osPermissionGranted: granted);
    return granted;
  }
}

final NotifierProvider<
  NotificationPreferencesNotifier,
  NotificationPreferencesState
>
notificationPreferencesProvider = NotifierProvider<
  NotificationPreferencesNotifier,
  NotificationPreferencesState
>(NotificationPreferencesNotifier.new);

class NotificationsListNotifier
    extends AsyncNotifier<List<NotificationItemEntity>> {
  static const Uuid _uuid = Uuid();

  @override
  Future<List<NotificationItemEntity>> build() {
    return ref.watch(notificationsRepositoryProvider).fetchNotifications();
  }

  Future<void> markRead(String id) async {
    await ref.read(notificationsRepositoryProvider).markRead(id);
    ref.invalidateSelf();
    await future;
  }

  Future<void> markAllRead() async {
    await ref.read(notificationsRepositoryProvider).markAllRead();
    ref.invalidateSelf();
    await future;
  }

  /// Evaluates upcoming classes, assignments, and examinations, creating
  /// reminders for enabled categories and firing OS alerts where permitted.
  Future<int> generateSmartReminders() async {
    final NotificationPreferencesState prefs = ref.read(
      notificationPreferencesProvider,
    );
    final NotificationsRepository repo = ref.read(
      notificationsRepositoryProvider,
    );
    final LocalNotificationService osService = ref.read(
      localNotificationServiceProvider,
    );
    final List<NotificationItemEntity> existing =
        state.value ?? const <NotificationItemEntity>[];
    final Set<String> existingTitles = existing
        .map((NotificationItemEntity n) => n.title)
        .toSet();

    int created = 0;
    final DateTime now = DateTime.now();

    // 1. Today's classes
    if (prefs.isEnabled(NotificationCategory.classes)) {
      final List<ClassScheduleEntity> todaysClasses =
          (ref.read(schedulesProvider).value ?? const <ClassScheduleEntity>[])
              .where((ClassScheduleEntity s) => s.dayOfWeek == now.weekday)
              .toList();
      for (final ClassScheduleEntity c in todaysClasses) {
        final String title = 'Class Today: ${c.courseName}';
        if (!existingTitles.contains(title)) {
          final NotificationItemEntity item = NotificationItemEntity(
            id: _uuid.v4(),
            userId: repo.activeUserId,
            category: NotificationCategory.classes,
            title: title,
            body: '${c.formattedTimeRange} in ${c.classroom}',
            targetRoute: AppRoutes.academic,
            createdAt: now,
          );
          await repo.createNotification(item);
          await osService.showLocalAlert(
            id: item.id.hashCode,
            title: item.title,
            body: item.body,
          );
          created += 1;
        }
      }
    }

    // 2. Upcoming assignments (within 3 days) & examinations (within 7 days)
    final List<AssignmentEntity> pending =
        (ref.read(assignmentsProvider).value ?? const <AssignmentEntity>[])
            .where((AssignmentEntity a) => !a.isCompleted)
            .toList();

    for (final AssignmentEntity a in pending) {
      final int hoursLeft = a.dueDate.difference(now).inHours;
      if (a.isExam &&
          hoursLeft <= 168 &&
          prefs.isEnabled(NotificationCategory.examinations)) {
        final String title = 'Exam Reminder: ${a.title}';
        if (!existingTitles.contains(title)) {
          final NotificationItemEntity item = NotificationItemEntity(
            id: _uuid.v4(),
            userId: repo.activeUserId,
            category: NotificationCategory.examinations,
            title: title,
            body: '${a.courseName} examination is coming up.',
            targetRoute: AppRoutes.examinations,
            createdAt: now,
          );
          await repo.createNotification(item);
          await osService.showLocalAlert(
            id: item.id.hashCode,
            title: item.title,
            body: item.body,
          );
          created += 1;
        }
      } else if (!a.isExam &&
          hoursLeft <= 72 &&
          prefs.isEnabled(NotificationCategory.assignments)) {
        final String title = 'Assignment Due Soon: ${a.title}';
        if (!existingTitles.contains(title)) {
          final NotificationItemEntity item = NotificationItemEntity(
            id: _uuid.v4(),
            userId: repo.activeUserId,
            category: NotificationCategory.assignments,
            title: title,
            body: 'Due soon for ${a.courseName}.',
            targetRoute: AppRoutes.academic,
            createdAt: now,
          );
          await repo.createNotification(item);
          await osService.showLocalAlert(
            id: item.id.hashCode,
            title: item.title,
            body: item.body,
          );
          created += 1;
        }
      }
    }

    if (created > 0) {
      ref.invalidateSelf();
      await future;
    }
    return created;
  }
}

final AsyncNotifierProvider<
  NotificationsListNotifier,
  List<NotificationItemEntity>
>
notificationsListProvider = AsyncNotifierProvider<
  NotificationsListNotifier,
  List<NotificationItemEntity>
>(NotificationsListNotifier.new);

final Provider<int> unreadNotificationCountProvider = Provider<int>((Ref ref) {
  final List<NotificationItemEntity> list =
      ref.watch(notificationsListProvider).value ??
      const <NotificationItemEntity>[];
  return list.where((NotificationItemEntity n) => !n.isRead).length;
});
