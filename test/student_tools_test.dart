import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/features/student_tools/domain/gpa_calculator.dart';
import 'package:unisphere/features/student_tools/domain/study_streak.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';

import 'support/test_app.dart';

StudySessionEntity _session(DateTime at, {int minutes = 30}) =>
    StudySessionEntity(
      id: '$at',
      userId: 'me',
      subjectName: 'Physics',
      durationMinutes: minutes,
      completedAt: at,
    );

void main() {
  group('GPA', () {
    const List<GradedCourse> courses = <GradedCourse>[
      GradedCourse(name: 'Maths', credits: 4, letter: 'A'),
      GradedCourse(name: 'Art', credits: 2, letter: 'B'),
      GradedCourse(name: 'Pending', credits: 3),
    ];

    test('is weighted by credits and ignores ungraded courses', () {
      expect(
        GpaCalculator.semester(courses, GradeScale.fourPoint),
        closeTo(22 / 6, 1e-9),
      );
      expect(
        GpaCalculator.semester(
          const <GradedCourse>[GradedCourse(name: 'x', credits: 3)],
          GradeScale.fourPoint,
        ),
        isNull,
      );
    });

    test('folds in earlier semesters', () {
      expect(
        GpaCalculator.cumulative(
          courses,
          GradeScale.fourPoint,
          previousGpa: 3,
          previousCredits: 30,
        ),
        closeTo((22 + 90) / 36, 1e-9),
      );
    });

    test('works out the final exam score, including the impossible', () {
      expect(
        GpaCalculator.neededOnFinal(current: 78, target: 80, finalWeight: 40),
        closeTo(83, 1e-9),
      );
      expect(
        GpaCalculator.neededOnFinal(current: 40, target: 90, finalWeight: 20),
        greaterThan(100),
      );
      expect(
        GpaCalculator.neededOnFinal(current: 95, target: 50, finalWeight: 20),
        lessThan(0),
      );
    });
  });

  group('Streak', () {
    final DateTime now = DateTime(2026, 12, 16, 9);

    test('yesterday keeps a streak alive until today is over', () {
      final StudyStreak s = StudyStreak.from(<StudySessionEntity>[
        _session(DateTime(2026, 12, 15, 23)),
        _session(DateTime(2026, 12, 14, 1)),
        _session(DateTime(2026, 12, 10)),
      ], now: now);
      expect(s.current, 2);
      expect(s.studiedToday, isFalse);
      expect(s.longest, 2);
    });

    test('a missed day resets it but keeps the record', () {
      final StudyStreak s = StudyStreak.from(<StudySessionEntity>[
        for (int d = 1; d <= 5; d++) _session(DateTime(2026, 12, d, 10)),
        _session(DateTime(2026, 12, 16, 8)),
        _session(DateTime(2026, 12, 16, 8, 30)),
      ], now: now);
      expect(s.current, 1);
      expect(s.longest, 5);
      expect(s.minutesByDay[DateTime(2026, 12, 16)], 60);
    });

    test('no sessions means no streak and no badges', () {
      final StudyStreak s = StudyStreak.from(
        const <StudySessionEntity>[],
        now: now,
      );
      expect(s.current, 0);
      expect(
        StudyBadge.all(s, flashcards: 0).where((StudyBadge b) => b.isEarned),
        isEmpty,
      );
    });

    test('the calendar starts on a Monday and ends this week', () {
      final DateTime start = StudyStreak.calendarStart(now, 12);
      expect(start.weekday, DateTime.monday);
      final DateTime last = StudyStreak.addDays(start, 12 * 7 - 1);
      expect(last.isBefore(DateTime(2026, 12, 16)), isFalse);
      expect(last.difference(DateTime(2026, 12, 16)).inDays, lessThan(7));
    });
  });

  testWidgets('adding a graded course shows and saves the GPA', (
    WidgetTester tester,
  ) async {
    final container = await pumpUniSphere(tester);
    await openRoute(tester, container, AppRoutes.gpa);
    await tester.ensureVisible(find.text('Add course'));
    await tester.tap(find.text('Add course'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Course name'),
      'Maths',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(UniSphereButton, 'Add course'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Grade'));
    await tester.tap(find.text('Grade'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('A-').last);
    await tester.pumpAndSettle();
    expect(find.text('3.70'), findsOneWidget);

    // Still there after leaving and coming back.
    await openRoute(tester, container, AppRoutes.home);
    await openRoute(tester, container, AppRoutes.gpa);
    expect(find.text('3.70'), findsOneWidget);
  });
}
