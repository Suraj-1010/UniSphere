import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:unisphere/app/app.dart';
import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/features/academic/data/academic_repository_impl.dart';
import 'package:unisphere/features/academic/domain/entities/assignment_entity.dart';
import 'package:unisphere/features/academic/domain/entities/attendance_entity.dart';
import 'package:unisphere/features/academic/domain/entities/class_schedule_entity.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';

void main() {
  group('Academic Domain & LocalAcademicRepository', () {
    test('computes weighted attendance percentages and <75% warnings', () {
      const AttendanceStatistics empty = AttendanceStatistics(
        presentCount: 0,
        lateCount: 0,
        absentCount: 0,
      );
      expect(empty.percentage, isNull);
      expect(empty.isBelowMinimumThreshold, isFalse);

      final List<AttendanceRecordEntity> logs = <AttendanceRecordEntity>[
        AttendanceRecordEntity(
          id: '1',
          userId: 'u1',
          courseId: 'c1',
          courseName: 'Algorithms',
          sessionDate: DateTime(2026, 11, 1),
          status: AttendanceStatus.present,
        ),
        AttendanceRecordEntity(
          id: '2',
          userId: 'u1',
          courseId: 'c1',
          courseName: 'Algorithms',
          sessionDate: DateTime(2026, 11, 2),
          status: AttendanceStatus.present,
        ),
        AttendanceRecordEntity(
          id: '3',
          userId: 'u1',
          courseId: 'c1',
          courseName: 'Algorithms',
          sessionDate: DateTime(2026, 11, 3),
          status: AttendanceStatus.present,
        ),
        AttendanceRecordEntity(
          id: '4',
          userId: 'u1',
          courseId: 'c1',
          courseName: 'Algorithms',
          sessionDate: DateTime(2026, 11, 4),
          status: AttendanceStatus.late,
        ),
        AttendanceRecordEntity(
          id: '5',
          userId: 'u1',
          courseId: 'c1',
          courseName: 'Algorithms',
          sessionDate: DateTime(2026, 11, 5),
          status: AttendanceStatus.absent,
        ),
      ];

      final AttendanceStatistics stats = AttendanceStatistics.fromRecords(logs);
      expect(stats.totalSessions, equals(5));
      // (3 + 0.5) / 5 * 100 = 70.0%
      expect(stats.percentage, closeTo(70.0, 0.001));
      expect(stats.isBelowMinimumThreshold, isTrue);
    });

    test(
      'enforces schedule time validation, deadline sorting, rename propagation, and cascade delete',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        final LocalAcademicRepository repo = LocalAcademicRepository(prefs);

        const CourseEntity course = CourseEntity(
          id: 'course-1',
          userId: 'local',
          courseCode: 'CS301',
          name: 'Algorithms',
          credits: 4.0,
          professorName: 'Dr. Knuth',
        );
        await repo.saveCourse(course);

        // Invalid schedule end <= start must throw AppException
        expect(
          () => repo.saveSchedule(
            const ClassScheduleEntity(
              id: 'sched-bad',
              userId: 'local',
              courseId: 'course-1',
              courseName: 'Algorithms',
              professorName: 'Dr. Knuth',
              classroom: 'Hall A',
              dayOfWeek: 1,
              startMinutes: 600,
              endMinutes: 540,
            ),
          ),
          throwsA(isA<AppException>()),
        );

        await repo.saveSchedule(
          const ClassScheduleEntity(
            id: 'sched-1',
            userId: 'local',
            courseId: 'course-1',
            courseName: 'Algorithms',
            professorName: 'Dr. Knuth',
            classroom: 'Room 101',
            dayOfWeek: 2,
            startMinutes: 540,
            endMinutes: 630,
          ),
        );

        // Save two assignments out of chronological order and check deadline sort
        await repo.saveAssignment(
          AssignmentEntity(
            id: 'asgn-later',
            userId: 'local',
            courseId: 'course-1',
            courseName: 'Algorithms',
            title: 'Final Project',
            dueDate: DateTime(2026, 12, 20),
          ),
        );
        await repo.saveAssignment(
          AssignmentEntity(
            id: 'asgn-sooner',
            userId: 'local',
            courseId: 'course-1',
            courseName: 'Algorithms',
            title: 'Homework 1',
            dueDate: DateTime(2026, 12, 5),
          ),
        );

        final List<AssignmentEntity> sorted = await repo.fetchAssignments();
        expect(sorted.first.title, equals('Homework 1'));
        expect(sorted.last.title, equals('Final Project'));

        // Renaming course propagates courseName to child schedules & assignments
        await repo.saveCourse(course.copyWith(name: 'Advanced Algorithms'));
        expect(
          (await repo.fetchSchedules()).single.courseName,
          equals('Advanced Algorithms'),
        );
        expect(
          (await repo.fetchAssignments()).first.courseName,
          equals('Advanced Algorithms'),
        );

        // Deleting course cascades to schedules & assignments
        await repo.deleteCourse('course-1');
        expect(await repo.fetchCourses(), isEmpty);
        expect(await repo.fetchSchedules(), isEmpty);
        expect(await repo.fetchAssignments(), isEmpty);
      },
    );
  });

  testWidgets(
    'End-to-end Academic CRUD updates Courses, Timetable, Assignments, Attendance, and Home Dashboard',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1236, 2745);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();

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

      // 1. Open Academic bottom tab and add a Course
      await tester.tap(find.text('Academic'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(UniSphereButton, 'Add Course First'));
      await tester.pumpAndSettle();

      final Finder courseFields = find.byType(TextFormField);
      await tester.enterText(courseFields.at(0), 'CS301');
      await tester.enterText(courseFields.at(1), '4.0');
      await tester.enterText(courseFields.at(2), 'Algorithms');
      await tester.enterText(courseFields.at(3), 'Dr. Knuth');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(UniSphereButton, 'Save Course'));
      await tester.pumpAndSettle();

      // 2. Add a Scheduled Class for Today's weekday via FAB
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      final Finder scheduleFields = find.byType(TextFormField);
      await tester.enterText(scheduleFields.at(0), 'Room 204');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      await tester.tap(
        find.widgetWithText(UniSphereButton, 'Add Class to Timetable'),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Room 204'), findsOneWidget);

      // 3. Switch to Assignments tab and add a pending Assignment
      await tester.tap(find.text('Assignments'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      final Finder assignmentFields = find.byType(TextFormField);
      await tester.enterText(assignmentFields.at(0), 'Graph Traversal Lab');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(UniSphereButton, 'Save Deadline'));
      await tester.pumpAndSettle();
      expect(find.text('Graph Traversal Lab'), findsOneWidget);

      // 4. Switch to Attendance tab and log Present attendance
      await tester.tap(find.text('Attendance'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(UniSphereButton, 'Save Attendance'));
      await tester.pumpAndSettle();
      expect(find.text('100.0%'), findsOneWidget);

      // 5. Switch to Courses tab and inspect CourseDetailScreen
      await tester.tap(find.text('Courses'));
      await tester.pumpAndSettle();
      expect(find.text('CS301 • Algorithms'), findsOneWidget);

      await tester.tap(find.text('CS301 • Algorithms'));
      await tester.pumpAndSettle();
      expect(find.text('Instructor: Dr. Knuth'), findsOneWidget);
      expect(find.text('Graph Traversal Lab'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 6. Return to Home Dashboard and verify live dynamic data sync
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();

      final Finder dashboardScroll = find.descendant(
        of: find.byType(RefreshIndicator),
        matching: find.byType(Scrollable),
      ).first;

      await tester.scrollUntilVisible(
        find.text('100.0%'),
        220,
        scrollable: dashboardScroll,
      );
      await tester.pumpAndSettle();
      expect(find.text('100.0%'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Room 204 • Dr. Knuth'),
        220,
        scrollable: dashboardScroll,
      );
      await tester.pumpAndSettle();
      expect(find.text('Room 204 • Dr. Knuth'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Graph Traversal Lab'),
        220,
        scrollable: dashboardScroll,
      );
      await tester.pumpAndSettle();
      expect(find.text('Graph Traversal Lab'), findsOneWidget);
    },
  );
}
