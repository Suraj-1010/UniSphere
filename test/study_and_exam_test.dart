import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:unisphere/app/app.dart';
import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/features/examination/data/examination_repository_impl.dart';
import 'package:unisphere/features/examination/domain/entities/exam_entities.dart';
import 'package:unisphere/features/study/data/study_repository_impl.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';

void main() {
  group('Study Hub & Examination Domain Logic', () {
    test('computes 7-day rolling study analytics and pinned note ordering', () async {
      final DateTime refNow = DateTime(2026, 11, 30, 18, 0);
      final List<StudySessionEntity> sessions = <StudySessionEntity>[
        StudySessionEntity(
          id: 's1',
          userId: 'local',
          subjectName: 'Algorithms',
          durationMinutes: 25,
          completedAt: DateTime(2026, 11, 30, 10, 0),
        ),
        StudySessionEntity(
          id: 's2',
          userId: 'local',
          subjectName: 'Calculus',
          durationMinutes: 50,
          completedAt: DateTime(2026, 11, 28, 14, 0),
        ),
        StudySessionEntity(
          id: 's3',
          userId: 'local',
          subjectName: 'Physics',
          durationMinutes: 40,
          completedAt: DateTime(2026, 11, 10, 14, 0),
        ),
      ];

      final StudyAnalyticsSummary summary = StudyAnalyticsSummary.compute(
        sessions,
        referenceNow: refNow,
      );
      expect(summary.todayMinutes, equals(25));
      expect(summary.weekTotalMinutes, equals(75));
      expect(summary.totalSessionsCount, equals(3));
      expect(summary.lastSevenDaysMinutes.last, equals(25));

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final LocalStudyRepository repo = LocalStudyRepository(prefs);

      expect(
        () => repo.logSession(
          StudySessionEntity(
            id: 'bad',
            userId: 'local',
            subjectName: 'Math',
            durationMinutes: 0,
            completedAt: refNow,
          ),
        ),
        throwsA(isA<AppException>()),
      );

      await repo.saveNote(
        StudyNoteEntity(
          id: 'n1',
          userId: 'local',
          subjectName: 'CS',
          title: 'Unpinned Note',
          content: 'Body 1',
          isPinned: false,
          updatedAt: refNow,
        ),
      );
      await repo.saveNote(
        StudyNoteEntity(
          id: 'n2',
          userId: 'local',
          subjectName: 'CS',
          title: 'Pinned Note',
          content: 'Body 2',
          isPinned: true,
          updatedAt: refNow.subtract(const Duration(hours: 2)),
        ),
      );

      final List<StudyNoteEntity> notes = await repo.fetchNotes();
      expect(notes.first.title, equals('Pinned Note'));
    });

    test('grades MCQs, validates quiz structure, and computes score trends', () async {
      const QuizEntity sampleQuiz = QuizEntity(
        id: 'q1',
        userId: 'local',
        courseName: 'CS301',
        title: 'Trees & Graphs',
        questions: <QuizQuestionEntity>[
          QuizQuestionEntity(
            id: 'qq1',
            quizId: 'q1',
            userId: 'local',
            sortOrder: 0,
            questionText: 'Time complexity of binary search?',
            options: <String>['O(1)', 'O(log n)', 'O(n)', 'O(n^2)'],
            correctOptionIndex: 1,
            explanation: 'Halves search space each step.',
          ),
          QuizQuestionEntity(
            id: 'qq2',
            quizId: 'q1',
            userId: 'local',
            sortOrder: 1,
            questionText: 'Data structure used by BFS?',
            options: <String>['Stack', 'Queue', 'Heap', 'Tree'],
            correctOptionIndex: 1,
            explanation: 'BFS explores level-by-level FIFO.',
          ),
        ],
      );

      final ({int correctAnswers, List<QuizQuestionEntity> wrongQuestions})
      graded = QuizGrader.evaluate(
        quiz: sampleQuiz,
        selectedAnswers: <String, int>{'qq1': 1, 'qq2': 0},
      );
      expect(graded.correctAnswers, equals(1));
      expect(graded.wrongQuestions.single.id, equals('qq2'));

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final LocalExaminationRepository examRepo = LocalExaminationRepository(
        prefs,
      );

      // Empty quiz rejected
      expect(
        () => examRepo.saveQuizWithQuestions(
          const QuizEntity(
            id: 'empty',
            userId: 'local',
            courseName: 'CS',
            title: 'Invalid',
            questions: <QuizQuestionEntity>[],
          ),
        ),
        throwsA(isA<AppException>()),
      );

      await examRepo.saveQuizWithQuestions(sampleQuiz);
      await examRepo.recordAttempt(
        QuizAttemptEntity(
          id: 'att-1',
          quizId: 'q1',
          userId: 'local',
          quizTitle: 'Trees & Graphs',
          courseName: 'CS301',
          totalQuestions: 2,
          correctAnswers: 1,
          durationSeconds: 42,
          selectedAnswers: const <String, int>{'qq1': 1, 'qq2': 0},
          completedAt: DateTime(2026, 11, 30, 12, 0),
        ),
      );
      await examRepo.recordAttempt(
        QuizAttemptEntity(
          id: 'att-2',
          quizId: 'q1',
          userId: 'local',
          quizTitle: 'Trees & Graphs',
          courseName: 'CS301',
          totalQuestions: 2,
          correctAnswers: 2,
          durationSeconds: 35,
          selectedAnswers: const <String, int>{'qq1': 1, 'qq2': 1},
          completedAt: DateTime(2026, 11, 30, 13, 0),
        ),
      );

      final ExamPerformanceSummary perf = ExamPerformanceSummary.fromAttempts(
        await examRepo.fetchAttempts(),
      );
      expect(perf.totalAttempts, equals(2));
      expect(perf.averageScorePercentage, closeTo(75.0, 0.01));
      expect(perf.bestScorePercentage, closeTo(100.0, 0.01));
    });
  });

  testWidgets(
    'Pomodoro logs study minutes to Dashboard, Flashcards flip/master, and Quiz Runner reviews wrong answers',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1236, 2745);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();

      // Seed a 2-question practice quiz in LocalExaminationRepository
      final LocalExaminationRepository seedExamRepo =
          LocalExaminationRepository(prefs);
      await seedExamRepo.saveQuizWithQuestions(
        const QuizEntity(
          id: 'quiz-algos',
          userId: 'local',
          courseName: 'CS301',
          title: 'Algorithms Practice Quiz',
          questions: <QuizQuestionEntity>[
            QuizQuestionEntity(
              id: 'q-1',
              quizId: 'quiz-algos',
              userId: 'local',
              sortOrder: 0,
              questionText: 'Worst-case complexity of Merge Sort?',
              options: <String>['O(n log n)', 'O(n^2)', 'O(n)', 'O(1)'],
              correctOptionIndex: 0,
              explanation: 'Merge sort divides in half and merges linearly.',
            ),
            QuizQuestionEntity(
              id: 'q-2',
              quizId: 'quiz-algos',
              userId: 'local',
              sortOrder: 1,
              questionText: 'Which traversal visits root before children?',
              options: <String>['Post-order', 'Pre-order', 'In-order', 'BFS'],
              correctOptionIndex: 1,
              explanation: 'Pre-order visits Node -> Left -> Right.',
            ),
          ],
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesServiceProvider.overrideWithValue(
              PreferencesService(prefs),
            ),
          ],
          child: const UniSphereApp(),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Open Study tab and complete a 25m Pomodoro focus session
      await tester.tap(find.text('Study'));
      await tester.pumpAndSettle();

      final Finder completeBtn = find.widgetWithText(
        UniSphereButton,
        'Complete & Log',
      );
      await tester.ensureVisible(completeBtn);
      await tester.tap(completeBtn);
      await tester.pumpAndSettle();

      expect(find.text('Today: 25m / 2h'), findsOneWidget);

      // Allow confirmation SnackBar to auto-dismiss before opening bottom sheet
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // 2. Switch to Flashcards sub-tab, create a card, flip, and master it
      await tester.tap(find.text('Flashcards'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.widgetWithText(UniSphereButton, 'Create First Flashcard'),
      );
      await tester.pumpAndSettle();

      final Finder cardFields = find.byType(TextFormField);
      await tester.enterText(cardFields.at(0), 'OS Concepts');
      await tester.enterText(cardFields.at(1), 'What is Thrashing?');
      await tester.enterText(cardFields.at(2), 'Excessive paging overhead.');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(UniSphereButton, 'Save Flashcard'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('OS Concepts'));
      await tester.pumpAndSettle();
      expect(find.text('What is Thrashing?'), findsOneWidget);

      await tester.tap(find.widgetWithText(UniSphereButton, 'Reveal Answer'));
      await tester.pumpAndSettle();
      expect(find.text('Excessive paging overhead.'), findsOneWidget);

      await tester.tap(find.widgetWithText(UniSphereButton, 'Mastered'));
      await tester.pumpAndSettle();
      expect(find.text('Deck Review Complete!'), findsOneWidget);

      await tester.tap(find.widgetWithText(UniSphereButton, 'Done'));
      await tester.pumpAndSettle();

      // 3. Open Quizzes & Exams -> take Algorithms Practice Quiz (1 right, 1 wrong)
      await tester.tap(find.text('Quizzes & Exams'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(UniSphereButton, 'Start Practice'));
      await tester.pumpAndSettle();

      // Question 1: choose correct answer 'O(n log n)'
      await tester.tap(find.text('O(n log n)'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(UniSphereButton, 'Next Question'));
      await tester.pumpAndSettle();

      // Question 2: choose wrong answer 'Post-order'
      await tester.tap(find.text('Post-order'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(UniSphereButton, 'Submit Exam'));
      await tester.pumpAndSettle();

      // Verify 50% score and Wrong-Answer Review + Explanation
      expect(find.text('50%'), findsOneWidget);
      await tester.tap(find.text('Wrong Answers (1)'));
      await tester.pumpAndSettle();

      expect(
        find.text('Pre-order visits Node -> Left -> Right.'),
        findsOneWidget,
      );
      expect(find.text('Correct answer: Pre-order'), findsOneWidget);

      await tester.tap(
        find.widgetWithText(UniSphereButton, 'Back to Exam Center'),
      );
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 4. Return to Home Dashboard and confirm live 25m / 2h study goal sync
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();

      final Finder dashboardScroll = find.descendant(
        of: find.byType(RefreshIndicator),
        matching: find.byType(Scrollable),
      ).first;
      await tester.scrollUntilVisible(
        find.text('25m / 2h'),
        220,
        scrollable: dashboardScroll,
      );
      await tester.pumpAndSettle();
      expect(find.text('25m / 2h'), findsOneWidget);
    },
  );
}
