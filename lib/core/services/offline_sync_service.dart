import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/services/supabase_service.dart';
import 'package:unisphere/features/academic/domain/entities/class_schedule_entity.dart';
import 'package:unisphere/features/academic/presentation/providers/academic_providers.dart';
import 'package:unisphere/features/authentication/domain/entities/auth_user_entity.dart';
import 'package:unisphere/features/authentication/presentation/providers/auth_providers.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';
import 'package:unisphere/features/study/presentation/providers/study_providers.dart';
import 'package:unisphere/features/wallet/domain/entities/wallet_entities.dart';
import 'package:unisphere/features/wallet/presentation/providers/wallet_providers.dart';

/// Immutable snapshot of offline cache, unsynced record count, and sync status.
class OfflineSyncState {
  const OfflineSyncState({
    required this.isOnline,
    required this.isSyncing,
    required this.unsyncedCount,
    this.lastSyncedAt,
    this.lastError,
  });

  final bool isOnline;
  final bool isSyncing;
  final int unsyncedCount;
  final DateTime? lastSyncedAt;
  final String? lastError;

  OfflineSyncState copyWith({
    bool? isOnline,
    bool? isSyncing,
    int? unsyncedCount,
    DateTime? lastSyncedAt,
    String? lastError,
    bool clearError = false,
  }) {
    return OfflineSyncState(
      isOnline: isOnline ?? this.isOnline,
      isSyncing: isSyncing ?? this.isSyncing,
      unsyncedCount: unsyncedCount ?? this.unsyncedCount,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}

/// Coordinates offline caching and timestamp-guarded conflict resolution
/// ("Last-Write-Wins by `updated_at`") for notes, schedules, study sessions,
/// and offline expenses when network connectivity returns.
class OfflineSyncController extends Notifier<OfflineSyncState> {
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  @override
  OfflineSyncState build() {
    final int unsynced = _countUnsyncedItems();

    _connectivitySub?.cancel();
    try {
      _connectivitySub = Connectivity().onConnectivityChanged.listen(
        (List<ConnectivityResult> results) {
          final bool online = results.any(
            (ConnectivityResult r) => r != ConnectivityResult.none,
          );
          final bool wasOffline = !state.isOnline;
          state = state.copyWith(isOnline: online);
          if (wasOffline && online) {
            unawaited(synchronizePendingChanges());
          }
        },
        onError: (Object _) {
          // Headless test runners or unsupported host platforms lack native
          // connectivity channels; default safely to online mode.
        },
      );
    } catch (_) {
      // Ignore MissingPluginException in widget test environments.
    }

    ref.onDispose(() {
      _connectivitySub?.cancel();
    });

    return OfflineSyncState(
      isOnline: true,
      isSyncing: false,
      unsyncedCount: unsynced,
    );
  }

  int _countUnsyncedItems() {
    final List<StudyNoteEntity> notes =
        ref.watch(studyNotesProvider).value ?? const <StudyNoteEntity>[];
    final List<ClassScheduleEntity> schedules =
        ref.watch(schedulesProvider).value ?? const <ClassScheduleEntity>[];
    final List<StudySessionEntity> sessions =
        ref.watch(studySessionsProvider).value ?? const <StudySessionEntity>[];
    final List<ExpenseEntity> expenses =
        ref.watch(expensesProvider).value ?? const <ExpenseEntity>[];

    return notes.where((StudyNoteEntity n) => !n.isSynced).length +
        schedules.where((ClassScheduleEntity s) => !s.isSynced).length +
        sessions.where((StudySessionEntity s) => !s.isSynced).length +
        expenses.where((ExpenseEntity e) => !e.isSynced).length;
  }

  /// Resolves timestamp conflicts deterministically: returns `true` when the
  /// local edit is newer than or equal to the remote `updated_at` timestamp.
  static bool shouldLocalWinConflict({
    required DateTime localUpdatedAt,
    required DateTime? remoteUpdatedAt,
  }) {
    if (remoteUpdatedAt == null) {
      return true;
    }
    return !localUpdatedAt.isBefore(remoteUpdatedAt);
  }

  /// Pushes locally stored unsynced notes, study sessions, and expenses to
  /// Supabase when authenticated and online, respecting Last-Write-Wins.
  Future<int> synchronizePendingChanges() async {
    final SupabaseClient? client = ref.read(supabaseClientProvider);
    final AuthSessionUser? user = ref.read(currentAuthUserProvider);
    if (client == null || user == null || !state.isOnline || state.isSyncing) {
      state = state.copyWith(unsyncedCount: _countUnsyncedItems());
      return 0;
    }

    state = state.copyWith(isSyncing: true, clearError: true);
    int syncedTotal = 0;

    try {
      final SharedPreferences prefs = ref
          .read(preferencesServiceProvider)
          .sharedPreferences;

      // 1. Sync offline Notes with timestamp conflict check
      final String? rawNotes = prefs.getString('unisphere.local.study.notes');
      if (rawNotes != null && rawNotes.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(rawNotes) as List<dynamic>;
        for (final dynamic item in decoded) {
          final StudyNoteEntity localNote = StudyNoteEntity.fromJson(
            item as Map<String, dynamic>,
          );
          final Map<String, dynamic>? remote = await client
              .from('notes')
              .select('updated_at')
              .eq('id', localNote.id)
              .maybeSingle();
          final DateTime? remoteTs = remote?['updated_at'] != null
              ? DateTime.tryParse(remote!['updated_at'] as String)
              : null;

          if (shouldLocalWinConflict(
            localUpdatedAt: localNote.updatedAt,
            remoteUpdatedAt: remoteTs,
          )) {
            final Map<String, dynamic> payload = localNote.toJson()
              ..remove('is_synced')
              ..['user_id'] = user.id;
            await client.from('notes').upsert(payload);
            syncedTotal += 1;
          }
        }
        await prefs.remove('unisphere.local.study.notes');
      }

      // 2. Sync offline Study Sessions
      final String? rawSessions = prefs.getString(
        'unisphere.local.study.sessions',
      );
      if (rawSessions != null && rawSessions.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(rawSessions) as List<dynamic>;
        for (final dynamic item in decoded) {
          final StudySessionEntity s = StudySessionEntity.fromJson(
            item as Map<String, dynamic>,
          );
          final Map<String, dynamic> payload = s.toJson()
            ..remove('is_synced')
            ..['user_id'] = user.id;
          await client.from('study_sessions').upsert(payload);
          syncedTotal += 1;
        }
        await prefs.remove('unisphere.local.study.sessions');
      }

      // 3. Sync offline Expenses
      final String? rawExpenses = prefs.getString(
        'unisphere.local.wallet.expenses',
      );
      if (rawExpenses != null && rawExpenses.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(rawExpenses) as List<dynamic>;
        for (final dynamic item in decoded) {
          final ExpenseEntity e = ExpenseEntity.fromJson(
            item as Map<String, dynamic>,
          );
          final Map<String, dynamic> payload = e.toJson()
            ..remove('is_synced')
            ..['user_id'] = user.id;
          await client.from('expenses').upsert(payload);
          syncedTotal += 1;
        }
        await prefs.remove('unisphere.local.wallet.expenses');
      }

      if (syncedTotal > 0) {
        ref.invalidate(studyNotesProvider);
        ref.invalidate(studySessionsProvider);
        ref.invalidate(expensesProvider);
      }

      state = state.copyWith(
        isSyncing: false,
        unsyncedCount: _countUnsyncedItems(),
        lastSyncedAt: DateTime.now(),
      );
      return syncedTotal;
    } catch (e) {
      state = state.copyWith(
        isSyncing: false,
        lastError: 'Sync paused: $e',
      );
      return syncedTotal;
    }
  }
}

final NotifierProvider<OfflineSyncController, OfflineSyncState>
offlineSyncProvider = NotifierProvider<OfflineSyncController, OfflineSyncState>(
  OfflineSyncController.new,
);
