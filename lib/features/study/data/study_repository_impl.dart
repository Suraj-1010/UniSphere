import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';
import 'package:unisphere/features/study/domain/study_repository.dart';

/// Cloud-backed [StudyRepository] persisting `notes`, `study_sessions`, and
/// `flashcards` to Supabase PostgreSQL while caching locally.
class SupabaseStudyRepository implements StudyRepository {
  const SupabaseStudyRepository({
    required this.client,
    required this.prefs,
    required this.activeUserId,
  });

  final SupabaseClient client;
  final SharedPreferences prefs;

  @override
  final String activeUserId;

  @override
  bool get isCloudBacked => true;

  String get _plannerKey => 'unisphere.study.$activeUserId.planner';

  @override
  Future<List<StudyNoteEntity>> fetchNotes() async {
    try {
      final List<Map<String, dynamic>> rows = await client
          .from('notes')
          .select()
          .eq('user_id', activeUserId)
          .order('is_pinned', ascending: false)
          .order('updated_at', ascending: false);

      final List<StudyNoteEntity> notes = rows
          .map(
            (Map<String, dynamic> r) =>
                StudyNoteEntity.fromJson(r, syncedOverride: true),
          )
          .toList();
      await prefs.setString(
        'unisphere.cache.$activeUserId.notes',
        jsonEncode(notes.map((e) => e.toJson()).toList()),
      );
      return notes;
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not load study notes (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<StudyNoteEntity> saveNote(StudyNoteEntity note) async {
    try {
      final Map<String, dynamic> payload = note
          .copyWith(isSynced: true, updatedAt: DateTime.now())
          .toJson()
        ..remove('is_synced')
        ..['user_id'] = activeUserId;

      final Map<String, dynamic> saved = await client
          .from('notes')
          .upsert(payload)
          .select()
          .single();

      return StudyNoteEntity.fromJson(saved, syncedOverride: true);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not save study note (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<void> deleteNote(String noteId) async {
    try {
      await client
          .from('notes')
          .delete()
          .eq('id', noteId)
          .eq('user_id', activeUserId);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not delete note (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<List<StudySessionEntity>> fetchSessions() async {
    try {
      final List<Map<String, dynamic>> rows = await client
          .from('study_sessions')
          .select()
          .eq('user_id', activeUserId)
          .order('completed_at', ascending: false);

      return rows
          .map(
            (Map<String, dynamic> r) =>
                StudySessionEntity.fromJson(r, syncedOverride: true),
          )
          .toList();
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not load study sessions (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<StudySessionEntity> logSession(StudySessionEntity session) async {
    if (session.durationMinutes <= 0) {
      throw const AppException(
        code: 'invalid_duration',
        message: 'Study session duration must be at least 1 minute.',
      );
    }
    try {
      final Map<String, dynamic> payload = session
          .copyWith(isSynced: true)
          .toJson()
        ..remove('is_synced')
        ..['user_id'] = activeUserId;

      final Map<String, dynamic> saved = await client
          .from('study_sessions')
          .upsert(payload)
          .select()
          .single();

      return StudySessionEntity.fromJson(saved, syncedOverride: true);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not log study session (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<void> deleteSession(String sessionId) async {
    try {
      await client
          .from('study_sessions')
          .delete()
          .eq('id', sessionId)
          .eq('user_id', activeUserId);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not delete study session (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<List<FlashcardEntity>> fetchFlashcards() async {
    try {
      final List<Map<String, dynamic>> rows = await client
          .from('flashcards')
          .select()
          .eq('user_id', activeUserId)
          .order('deck_name', ascending: true);

      return rows
          .map(
            (Map<String, dynamic> r) =>
                FlashcardEntity.fromJson(r, syncedOverride: true),
          )
          .toList();
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not load flashcards (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<FlashcardEntity> saveFlashcard(FlashcardEntity card) async {
    try {
      final Map<String, dynamic> payload = card
          .copyWith(isSynced: true)
          .toJson()
        ..remove('is_synced')
        ..['user_id'] = activeUserId;

      final Map<String, dynamic> saved = await client
          .from('flashcards')
          .upsert(payload)
          .select()
          .single();

      return FlashcardEntity.fromJson(saved, syncedOverride: true);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not save flashcard (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<void> deleteFlashcard(String cardId) async {
    try {
      await client
          .from('flashcards')
          .delete()
          .eq('id', cardId)
          .eq('user_id', activeUserId);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not delete flashcard (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<List<StudyPlanTask>> fetchStudyPlanTasks() async {
    final String? raw = prefs.getString(_plannerKey);
    if (raw == null || raw.isEmpty) {
      return <StudyPlanTask>[];
    }
    final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((dynamic e) => StudyPlanTask.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> saveStudyPlanTasks(List<StudyPlanTask> tasks) async {
    await prefs.setString(
      _plannerKey,
      jsonEncode(tasks.map((e) => e.toJson()).toList()),
    );
  }
}

/// Local-persistence [StudyRepository] backed by [SharedPreferences].
class LocalStudyRepository implements StudyRepository {
  const LocalStudyRepository(this._prefs);

  final SharedPreferences _prefs;

  static const String _notesKey = 'unisphere.local.study.notes';
  static const String _sessionsKey = 'unisphere.local.study.sessions';
  static const String _flashcardsKey = 'unisphere.local.study.flashcards';
  static const String _plannerKey = 'unisphere.local.study.planner';

  @override
  bool get isCloudBacked => false;

  @override
  String get activeUserId => 'local';

  @override
  Future<List<StudyNoteEntity>> fetchNotes() async {
    final List<StudyNoteEntity> list = _readList(
      _notesKey,
      (Map<String, dynamic> m) =>
          StudyNoteEntity.fromJson(m, syncedOverride: false),
    );
    list.sort((StudyNoteEntity a, StudyNoteEntity b) {
      if (a.isPinned != b.isPinned) {
        return a.isPinned ? -1 : 1;
      }
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return list;
  }

  @override
  Future<StudyNoteEntity> saveNote(StudyNoteEntity note) async {
    final StudyNoteEntity stored = note.copyWith(
      isSynced: false,
      updatedAt: DateTime.now(),
    );
    final List<StudyNoteEntity> current = await fetchNotes();
    final int idx = current.indexWhere((n) => n.id == stored.id);
    if (idx >= 0) {
      current[idx] = stored;
    } else {
      current.add(stored);
    }
    await _writeList(_notesKey, current.map((e) => e.toJson()).toList());
    return stored;
  }

  @override
  Future<void> deleteNote(String noteId) async {
    final List<StudyNoteEntity> current = await fetchNotes();
    current.removeWhere((StudyNoteEntity n) => n.id == noteId);
    await _writeList(_notesKey, current.map((e) => e.toJson()).toList());
  }

  @override
  Future<List<StudySessionEntity>> fetchSessions() async {
    final List<StudySessionEntity> list = _readList(
      _sessionsKey,
      (Map<String, dynamic> m) =>
          StudySessionEntity.fromJson(m, syncedOverride: false),
    );
    list.sort(
      (StudySessionEntity a, StudySessionEntity b) =>
          b.completedAt.compareTo(a.completedAt),
    );
    return list;
  }

  @override
  Future<StudySessionEntity> logSession(StudySessionEntity session) async {
    if (session.durationMinutes <= 0) {
      throw const AppException(
        code: 'invalid_duration',
        message: 'Study session duration must be at least 1 minute.',
      );
    }
    final StudySessionEntity stored = session.copyWith(isSynced: false);
    final List<StudySessionEntity> current = await fetchSessions();
    current.insert(0, stored);
    await _writeList(_sessionsKey, current.map((e) => e.toJson()).toList());
    return stored;
  }

  @override
  Future<void> deleteSession(String sessionId) async {
    final List<StudySessionEntity> current = await fetchSessions();
    current.removeWhere((StudySessionEntity s) => s.id == sessionId);
    await _writeList(_sessionsKey, current.map((e) => e.toJson()).toList());
  }

  @override
  Future<List<FlashcardEntity>> fetchFlashcards() async {
    return _readList(
      _flashcardsKey,
      (Map<String, dynamic> m) =>
          FlashcardEntity.fromJson(m, syncedOverride: false),
    );
  }

  @override
  Future<FlashcardEntity> saveFlashcard(FlashcardEntity card) async {
    final FlashcardEntity stored = card.copyWith(isSynced: false);
    final List<FlashcardEntity> current = await fetchFlashcards();
    final int idx = current.indexWhere((c) => c.id == stored.id);
    if (idx >= 0) {
      current[idx] = stored;
    } else {
      current.add(stored);
    }
    await _writeList(_flashcardsKey, current.map((e) => e.toJson()).toList());
    return stored;
  }

  @override
  Future<void> deleteFlashcard(String cardId) async {
    final List<FlashcardEntity> current = await fetchFlashcards();
    current.removeWhere((FlashcardEntity c) => c.id == cardId);
    await _writeList(_flashcardsKey, current.map((e) => e.toJson()).toList());
  }

  @override
  Future<List<StudyPlanTask>> fetchStudyPlanTasks() async {
    return _readList(_plannerKey, StudyPlanTask.fromJson);
  }

  @override
  Future<void> saveStudyPlanTasks(List<StudyPlanTask> tasks) async {
    await _writeList(_plannerKey, tasks.map((e) => e.toJson()).toList());
  }

  List<T> _readList<T>(
    String key,
    T Function(Map<String, dynamic> map) parser,
  ) {
    final String? raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) {
      return <T>[];
    }
    final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((dynamic item) => parser(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> _writeList(
    String key,
    List<Map<String, dynamic>> items,
  ) async {
    await _prefs.setString(key, jsonEncode(items));
  }
}
