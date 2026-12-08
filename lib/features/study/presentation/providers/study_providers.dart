import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/services/supabase_service.dart';
import 'package:unisphere/features/authentication/domain/entities/auth_user_entity.dart';
import 'package:unisphere/features/authentication/presentation/providers/auth_providers.dart';
import 'package:unisphere/features/study/data/study_repository_impl.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';
import 'package:unisphere/features/study/domain/study_repository.dart';
import 'package:uuid/uuid.dart';

final Provider<StudyRepository> studyRepositoryProvider =
    Provider<StudyRepository>((Ref ref) {
  final SharedPreferences prefs = ref
      .watch(preferencesServiceProvider)
      .sharedPreferences;
  final SupabaseClient? client = ref.watch(supabaseClientProvider);
  final AuthSessionUser? user = ref.watch(currentAuthUserProvider);

  if (client != null && user != null) {
    return SupabaseStudyRepository(
      client: client,
      prefs: prefs,
      activeUserId: user.id,
    );
  }
  return LocalStudyRepository(prefs);
});

// ---------------------------------------------------------------------------
// Digital Notes
// ---------------------------------------------------------------------------
class StudyNotesNotifier extends AsyncNotifier<List<StudyNoteEntity>> {
  @override
  Future<List<StudyNoteEntity>> build() {
    return ref.watch(studyRepositoryProvider).fetchNotes();
  }

  Future<StudyNoteEntity> saveNote(StudyNoteEntity note) async {
    final StudyNoteEntity saved = await ref
        .read(studyRepositoryProvider)
        .saveNote(note);
    ref.invalidateSelf();
    await future;
    return saved;
  }

  Future<void> togglePin(StudyNoteEntity note) async {
    await saveNote(note.copyWith(isPinned: !note.isPinned));
  }

  Future<void> deleteNote(String noteId) async {
    await ref.read(studyRepositoryProvider).deleteNote(noteId);
    ref.invalidateSelf();
    await future;
  }
}

final AsyncNotifierProvider<StudyNotesNotifier, List<StudyNoteEntity>>
studyNotesProvider =
    AsyncNotifierProvider<StudyNotesNotifier, List<StudyNoteEntity>>(
      StudyNotesNotifier.new,
    );

// ---------------------------------------------------------------------------
// Study Sessions & Analytics
// ---------------------------------------------------------------------------
class StudySessionsNotifier extends AsyncNotifier<List<StudySessionEntity>> {
  @override
  Future<List<StudySessionEntity>> build() {
    return ref.watch(studyRepositoryProvider).fetchSessions();
  }

  Future<StudySessionEntity> logSession(StudySessionEntity session) async {
    final StudySessionEntity saved = await ref
        .read(studyRepositoryProvider)
        .logSession(session);
    ref.invalidateSelf();
    await future;
    return saved;
  }

  Future<void> deleteSession(String sessionId) async {
    await ref.read(studyRepositoryProvider).deleteSession(sessionId);
    ref.invalidateSelf();
    await future;
  }
}

final AsyncNotifierProvider<StudySessionsNotifier, List<StudySessionEntity>>
studySessionsProvider =
    AsyncNotifierProvider<StudySessionsNotifier, List<StudySessionEntity>>(
      StudySessionsNotifier.new,
    );

final Provider<StudyAnalyticsSummary> studyAnalyticsProvider =
    Provider<StudyAnalyticsSummary>((Ref ref) {
  final List<StudySessionEntity> sessions =
      ref.watch(studySessionsProvider).value ?? const <StudySessionEntity>[];
  return StudyAnalyticsSummary.compute(sessions);
});

// ---------------------------------------------------------------------------
// Flashcards & Custom Decks
// ---------------------------------------------------------------------------
class FlashcardsNotifier extends AsyncNotifier<List<FlashcardEntity>> {
  @override
  Future<List<FlashcardEntity>> build() {
    return ref.watch(studyRepositoryProvider).fetchFlashcards();
  }

  Future<FlashcardEntity> saveFlashcard(FlashcardEntity card) async {
    final FlashcardEntity saved = await ref
        .read(studyRepositoryProvider)
        .saveFlashcard(card);
    ref.invalidateSelf();
    await future;
    return saved;
  }

  Future<void> updateMastery(FlashcardEntity card, int masteryLevel) async {
    await saveFlashcard(
      card.copyWith(
        masteryLevel: masteryLevel.clamp(0, 2),
        lastReviewedAt: DateTime.now(),
      ),
    );
  }

  Future<void> deleteFlashcard(String cardId) async {
    await ref.read(studyRepositoryProvider).deleteFlashcard(cardId);
    ref.invalidateSelf();
    await future;
  }

  Future<void> deleteDeck(String deckName) async {
    final List<FlashcardEntity> cards = state.value ?? const <FlashcardEntity>[];
    final StudyRepository repo = ref.read(studyRepositoryProvider);
    for (final FlashcardEntity card in cards) {
      if (card.deckName == deckName) {
        await repo.deleteFlashcard(card.id);
      }
    }
    ref.invalidateSelf();
    await future;
  }
}

final AsyncNotifierProvider<FlashcardsNotifier, List<FlashcardEntity>>
flashcardsProvider =
    AsyncNotifierProvider<FlashcardsNotifier, List<FlashcardEntity>>(
      FlashcardsNotifier.new,
    );

// ---------------------------------------------------------------------------
// Study Planner Tasks
// ---------------------------------------------------------------------------
class StudyPlannerNotifier extends AsyncNotifier<List<StudyPlanTask>> {
  static const Uuid _uuid = Uuid();

  @override
  Future<List<StudyPlanTask>> build() {
    return ref.watch(studyRepositoryProvider).fetchStudyPlanTasks();
  }

  Future<void> addTask({
    required String title,
    required String subjectName,
    required int targetMinutes,
  }) async {
    final List<StudyPlanTask> current = List<StudyPlanTask>.from(
      state.value ?? const <StudyPlanTask>[],
    );
    current.insert(
      0,
      StudyPlanTask(
        id: _uuid.v4(),
        title: title.trim(),
        subjectName: subjectName.trim(),
        targetMinutes: targetMinutes,
      ),
    );
    await ref.read(studyRepositoryProvider).saveStudyPlanTasks(current);
    state = AsyncData<List<StudyPlanTask>>(current);
  }

  Future<void> toggleTask(String taskId) async {
    final List<StudyPlanTask> current = (state.value ?? const <StudyPlanTask>[])
        .map(
          (StudyPlanTask t) =>
              t.id == taskId ? t.copyWith(isCompleted: !t.isCompleted) : t,
        )
        .toList();
    await ref.read(studyRepositoryProvider).saveStudyPlanTasks(current);
    state = AsyncData<List<StudyPlanTask>>(current);
  }

  Future<void> deleteTask(String taskId) async {
    final List<StudyPlanTask> current = (state.value ?? const <StudyPlanTask>[])
        .where((StudyPlanTask t) => t.id != taskId)
        .toList();
    await ref.read(studyRepositoryProvider).saveStudyPlanTasks(current);
    state = AsyncData<List<StudyPlanTask>>(current);
  }
}

final AsyncNotifierProvider<StudyPlannerNotifier, List<StudyPlanTask>>
studyPlannerProvider =
    AsyncNotifierProvider<StudyPlannerNotifier, List<StudyPlanTask>>(
      StudyPlannerNotifier.new,
    );

// ---------------------------------------------------------------------------
// Pomodoro Timer State & Controller
// ---------------------------------------------------------------------------
enum PomodoroPreset {
  pomodoro25(minutes: 25, label: 'Pomodoro (25m)', isBreak: false),
  deepWork50(minutes: 50, label: 'Deep Work (50m)', isBreak: false),
  shortBreak5(minutes: 5, label: 'Short Break (5m)', isBreak: true),
  longBreak15(minutes: 15, label: 'Long Break (15m)', isBreak: true);

  const PomodoroPreset({
    required this.minutes,
    required this.label,
    required this.isBreak,
  });

  final int minutes;
  final String label;
  final bool isBreak;
}

class PomodoroTimerState {
  const PomodoroTimerState({
    required this.preset,
    required this.remainingSeconds,
    required this.isRunning,
    required this.subjectName,
    this.courseId,
  });

  final PomodoroPreset preset;
  final int remainingSeconds;
  final bool isRunning;
  final String subjectName;
  final String? courseId;

  int get totalSeconds => preset.minutes * 60;

  double get progress =>
      totalSeconds > 0 ? 1.0 - (remainingSeconds / totalSeconds) : 0.0;

  String get formattedClock {
    final int mins = remainingSeconds ~/ 60;
    final int secs = remainingSeconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  PomodoroTimerState copyWith({
    PomodoroPreset? preset,
    int? remainingSeconds,
    bool? isRunning,
    String? subjectName,
    String? courseId,
    bool clearCourseId = false,
  }) {
    return PomodoroTimerState(
      preset: preset ?? this.preset,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      isRunning: isRunning ?? this.isRunning,
      subjectName: subjectName ?? this.subjectName,
      courseId: clearCourseId ? null : (courseId ?? this.courseId),
    );
  }
}

class PomodoroTimerNotifier extends Notifier<PomodoroTimerState> {
  static const Uuid _uuid = Uuid();
  Timer? _ticker;

  @override
  PomodoroTimerState build() {
    ref.onDispose(() => _ticker?.cancel());
    return PomodoroTimerState(
      preset: PomodoroPreset.pomodoro25,
      remainingSeconds: PomodoroPreset.pomodoro25.minutes * 60,
      isRunning: false,
      subjectName: 'General Study',
    );
  }

  void selectPreset(PomodoroPreset preset) {
    _ticker?.cancel();
    state = state.copyWith(
      preset: preset,
      remainingSeconds: preset.minutes * 60,
      isRunning: false,
    );
  }

  void setSubject({required String subjectName, String? courseId}) {
    state = state.copyWith(
      subjectName: subjectName,
      courseId: courseId,
      clearCourseId: courseId == null,
    );
  }

  void toggleRunning() {
    if (state.isRunning) {
      _ticker?.cancel();
      state = state.copyWith(isRunning: false);
      return;
    }
    state = state.copyWith(isRunning: true);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (state.remainingSeconds <= 1) {
        unawaited(completeCurrentFocusSession());
      } else {
        state = state.copyWith(remainingSeconds: state.remainingSeconds - 1);
      }
    });
  }

  void reset() {
    _ticker?.cancel();
    state = state.copyWith(
      remainingSeconds: state.preset.minutes * 60,
      isRunning: false,
    );
  }

  /// Completes the active session and logs study minutes when not on a break.
  Future<StudySessionEntity?> completeCurrentFocusSession() async {
    _ticker?.cancel();
    final PomodoroTimerState snapshot = state;
    state = snapshot.copyWith(
      remainingSeconds: snapshot.preset.minutes * 60,
      isRunning: false,
    );

    if (snapshot.preset.isBreak) {
      return null;
    }

    final int elapsedMinutes =
        ((snapshot.totalSeconds - snapshot.remainingSeconds) / 60).ceil();
    final int loggedMinutes = elapsedMinutes >= 1
        ? elapsedMinutes
        : snapshot.preset.minutes;

    final String userId = ref.read(studyRepositoryProvider).activeUserId;
    final StudySessionEntity session = StudySessionEntity(
      id: _uuid.v4(),
      userId: userId,
      courseId: snapshot.courseId,
      subjectName: snapshot.subjectName,
      durationMinutes: loggedMinutes,
      sessionType: snapshot.preset == PomodoroPreset.deepWork50
          ? StudySessionType.deepWork
          : StudySessionType.pomodoro,
      completedAt: DateTime.now(),
    );

    return ref.read(studySessionsProvider.notifier).logSession(session);
  }
}

final NotifierProvider<PomodoroTimerNotifier, PomodoroTimerState>
pomodoroTimerProvider =
    NotifierProvider<PomodoroTimerNotifier, PomodoroTimerState>(
      PomodoroTimerNotifier.new,
    );
