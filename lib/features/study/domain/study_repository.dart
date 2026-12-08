import 'package:unisphere/features/study/domain/entities/study_entities.dart';

/// Repository contract for Module 4: Study Hub (`notes`, `study_sessions`,
/// `flashcards`, and Study Planner tasks).
abstract interface class StudyRepository {
  bool get isCloudBacked;
  String get activeUserId;

  // Digital Notes
  Future<List<StudyNoteEntity>> fetchNotes();
  Future<StudyNoteEntity> saveNote(StudyNoteEntity note);
  Future<void> deleteNote(String noteId);

  // Study Sessions
  Future<List<StudySessionEntity>> fetchSessions();
  Future<StudySessionEntity> logSession(StudySessionEntity session);
  Future<void> deleteSession(String sessionId);

  // Flashcards
  Future<List<FlashcardEntity>> fetchFlashcards();
  Future<FlashcardEntity> saveFlashcard(FlashcardEntity card);
  Future<void> deleteFlashcard(String cardId);

  // Daily Study Planner Tasks
  Future<List<StudyPlanTask>> fetchStudyPlanTasks();
  Future<void> saveStudyPlanTasks(List<StudyPlanTask> tasks);
}
