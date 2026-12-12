import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unisphere/app/app.dart';
import 'package:unisphere/app/router.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/features/community/presentation/screens/messaging_screens.dart';
import 'package:unisphere/features/profile/presentation/providers/user_preferences_provider.dart';
import 'package:unisphere/shared/models/social_models.dart';

void main() {
  group('CampusRole, ConversationEntity & ChatMessageEntity models', () {
    test('serializes Student metadata and strips Student fields for Teacher', () {
      final DateTime now = DateTime(2026, 12, 10, 9, 30);
      final ConversationEntity conv = ConversationEntity(
        id: 'conv-1',
        participantOneId: 'stu-1',
        participantOneName: 'Aarav Patel',
        participantOneRole: CampusRole.student,
        participantOneStudentId: 'STU-2041',
        participantOneDepartment: 'Computer Science',
        participantTwoId: 'tch-1',
        participantTwoName: 'Prof. Sarah Jenkins',
        participantTwoRole: CampusRole.teacher,
        participantTwoStudentId: 'SHOULD-BE-STRIPPED',
        participantTwoDepartment: 'SHOULD-BE-STRIPPED',
        updatedAt: now,
      );

      final ConversationEntity restored = ConversationEntity.fromJson(
        conv.toJson(),
      );

      // From Teacher's perspective looking at Student peer:
      expect(restored.peerNameFor('tch-1'), equals('Aarav Patel'));
      expect(restored.peerRoleFor('tch-1'), equals(CampusRole.student));
      expect(restored.peerStudentIdFor('tch-1'), equals('STU-2041'));
      expect(restored.peerDepartmentFor('tch-1'), equals('Computer Science'));

      // From Student's perspective looking at Teacher peer:
      expect(restored.peerNameFor('stu-1'), equals('Prof. Sarah Jenkins'));
      expect(restored.peerRoleFor('stu-1'), equals(CampusRole.teacher));
      expect(restored.peerStudentIdFor('stu-1'), isNull);
      expect(restored.peerDepartmentFor('stu-1'), isNull);

      final ChatMessageEntity studentMsg = ChatMessageEntity.fromJson(
        ChatMessageEntity(
          id: 'm-1',
          conversationId: 'conv-1',
          senderId: 'stu-1',
          senderName: 'Aarav Patel',
          senderRole: CampusRole.student,
          senderStudentId: 'STU-2041',
          senderDepartment: 'Computer Science',
          body: 'Good morning Professor!',
          createdAt: now,
        ).toJson(),
      );
      expect(studentMsg.senderRole, equals(CampusRole.student));
      expect(studentMsg.senderStudentId, equals('STU-2041'));
      expect(studentMsg.senderDepartment, equals('Computer Science'));

      final ChatMessageEntity teacherMsg = ChatMessageEntity.fromJson(
        ChatMessageEntity(
          id: 'm-2',
          conversationId: 'conv-1',
          senderId: 'tch-1',
          senderName: 'Prof. Sarah Jenkins',
          senderRole: CampusRole.teacher,
          senderStudentId: 'IGNORED',
          senderDepartment: 'IGNORED',
          body: 'Hello Aarav, happy to help!',
          createdAt: now,
        ).toJson(),
      );
      expect(teacherMsg.senderRole, equals(CampusRole.teacher));
      expect(teacherMsg.senderStudentId, isNull);
      expect(teacherMsg.senderDepartment, isNull);
    });

    test('persists local chat identity across Student and Teacher roles', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final ProviderContainer container = ProviderContainer(
        overrides: [
          preferencesServiceProvider.overrideWithValue(
            PreferencesService(prefs),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container
          .read(userPreferencesProvider.notifier)
          .updateChatIdentity(
            role: CampusRole.student,
            displayName: 'Aarav Patel',
            studentIdNumber: 'STU-2041',
            department: 'Computer Science',
          );

      final UserPreferencesState asStudent = container.read(
        userPreferencesProvider,
      );
      expect(asStudent.campusRole, equals(CampusRole.student));
      expect(asStudent.chatDisplayName, equals('Aarav Patel'));
      expect(asStudent.studentIdNumber, equals('STU-2041'));
      expect(asStudent.department, equals('Computer Science'));

      await container
          .read(userPreferencesProvider.notifier)
          .updateChatIdentity(
            role: CampusRole.teacher,
            displayName: 'Prof. Sarah Jenkins',
            studentIdNumber: 'STU-2041',
            department: 'Computer Science',
          );

      final UserPreferencesState asTeacher = container.read(
        userPreferencesProvider,
      );
      expect(asTeacher.campusRole, equals(CampusRole.teacher));
      expect(asTeacher.chatDisplayName, equals('Prof. Sarah Jenkins'));
      expect(asTeacher.studentIdNumber, isNull);
      expect(asTeacher.department, isNull);
    });
  });

  group('CampusIdentityDisplay & Student-Teacher Chat UI', () {
    testWidgets(
      'displays Name, ID, Department, and Student for students vs Name and Teacher only for teachers',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Column(
                children: <Widget>[
                  CampusIdentityDisplay(
                    name: 'Aarav Patel',
                    role: CampusRole.student,
                    studentId: 'STU-2041',
                    department: 'Computer Science',
                  ),
                  CampusIdentityDisplay(
                    name: 'Prof. Sarah Jenkins',
                    role: CampusRole.teacher,
                    studentId: 'SHOULD-NOT-SHOW',
                    department: 'SHOULD-NOT-SHOW',
                  ),
                ],
              ),
            ),
          ),
        );

        // Student displays Name, Student badge, ID, and Department
        expect(find.text('Aarav Patel'), findsOneWidget);
        expect(find.text('Student'), findsOneWidget);
        expect(find.text('ID: STU-2041'), findsOneWidget);
        expect(find.text('Dept: Computer Science'), findsOneWidget);

        // Teacher displays Name and Teacher badge ONLY (no ID or Department)
        expect(find.text('Prof. Sarah Jenkins'), findsOneWidget);
        expect(find.text('Teacher'), findsOneWidget);
        expect(find.textContaining('SHOULD-NOT-SHOW'), findsNothing);
      },
    );

    testWidgets(
      'supports full Student <-> Teacher chat flow in InboxScreen and ChatThreadScreen',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1290, 2796);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        final ProviderContainer container = ProviderContainer(
          overrides: [
            preferencesServiceProvider.overrideWithValue(
              PreferencesService(prefs),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const UniSphereApp(),
          ),
        );
        await tester.pumpAndSettle();

        final GoRouter router = container.read(appRouterProvider);
        unawaited(router.push(AppRoutes.messages));
        await tester.pumpAndSettle();

        expect(find.text('Messages'), findsOneWidget);
        expect(find.text('My Chat Identity'), findsOneWidget);

        // 1. Edit My Chat Identity as a Student (Aarav Patel, STU-2041, Computer Science)
        await tester.tap(find.text('Edit Identity'));
        await tester.pumpAndSettle();

        final Finder identityFields = find.byType(TextFormField);
        await tester.enterText(identityFields.at(0), 'Aarav Patel');
        await tester.enterText(identityFields.at(1), 'STU-2041');
        await tester.enterText(identityFields.at(2), 'Computer Science');
        await tester.tap(
          find.widgetWithText(UniSphereButton, 'Save Identity'),
        );
        await tester.pumpAndSettle();

        expect(find.text('Aarav Patel'), findsOneWidget);
        expect(find.text('Student'), findsOneWidget);
        expect(find.text('ID: STU-2041'), findsOneWidget);
        expect(find.text('Dept: Computer Science'), findsOneWidget);

        // 2. Start a New Chat with a Teacher (Prof. Deborah Stone)
        await tester.tap(find.text('New Chat'));
        await tester.pumpAndSettle();

        // Since current user is a Student, New Chat defaults recipient to Teacher
        // and only asks for Teacher Name + optional Topic (no Student ID / Dept fields).
        final Finder teacherChatFields = find.byType(TextFormField);
        expect(teacherChatFields, findsNWidgets(2));
        await tester.enterText(teacherChatFields.at(0), 'Prof. Deborah Stone');
        await tester.enterText(teacherChatFields.at(1), 'Algorithms Midterm');
        await tester.tap(find.widgetWithText(UniSphereButton, 'Start Chat'));
        await tester.pumpAndSettle();

        // Verify ChatThreadScreen AppBar displays Teacher Name + Teacher badge (no ID/Dept)
        expect(find.text('Prof. Deborah Stone'), findsOneWidget);
        expect(find.text('Teacher'), findsOneWidget);
        expect(find.textContaining('ID:'), findsNothing);
        expect(find.textContaining('Dept:'), findsNothing);

        // Send message as Student -> message card must display Student Name, ID, Dept & Student role
        await tester.enterText(
          find.byType(TextField),
          'Hello Professor, could we review dynamic programming?',
        );
        await tester.tap(find.byTooltip('Send message'));
        await tester.pumpAndSettle();

        expect(
          find.text('Hello Professor, could we review dynamic programming?'),
          findsOneWidget,
        );
        expect(find.text('Aarav Patel'), findsOneWidget);
        expect(find.text('Student'), findsOneWidget);
        expect(find.text('ID: STU-2041'), findsOneWidget);
        expect(find.text('Dept: Computer Science'), findsOneWidget);

        // Return to InboxScreen -> verify Teacher thread tile displays Name & Teacher only
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('Prof. Deborah Stone'), findsOneWidget);
        expect(find.text('Teacher'), findsOneWidget);

        // 3. Switch My Chat Identity to Teacher (Dr. Alan Turing)
        await tester.tap(find.text('Edit Identity'));
        await tester.pumpAndSettle();

        // Tap 'Teacher' segment inside SegmentedButton
        await tester.tap(find.descendant(
          of: find.byType(SegmentedButton<CampusRole>),
          matching: find.text('Teacher'),
        ));
        await tester.pumpAndSettle();

        // Student ID & Department fields disappear for Teacher
        final Finder teacherIdentityFields = find.byType(TextFormField);
        expect(teacherIdentityFields, findsOneWidget);
        await tester.enterText(teacherIdentityFields.first, 'Dr. Alan Turing');
        await tester.tap(
          find.widgetWithText(UniSphereButton, 'Save Identity'),
        );
        await tester.pumpAndSettle();

        expect(find.text('Dr. Alan Turing'), findsOneWidget);
        expect(find.textContaining('ID: STU-2041'), findsNothing);

        // 4. Start a New Chat with a Student (Priya Nair, STU-5502, Data Science)
        await tester.tap(find.text('New Chat'));
        await tester.pumpAndSettle();

        // Since current user is now a Teacher, New Chat defaults recipient to Student
        final Finder studentChatFields = find.byType(TextFormField);
        expect(studentChatFields, findsNWidgets(4));
        await tester.enterText(studentChatFields.at(0), 'Priya Nair');
        await tester.enterText(studentChatFields.at(1), 'STU-5502');
        await tester.enterText(studentChatFields.at(2), 'Data Science');
        await tester.tap(find.widgetWithText(UniSphereButton, 'Start Chat'));
        await tester.pumpAndSettle();

        // Verify ChatThreadScreen AppBar shows Student Name, Student badge, ID, and Department
        expect(find.text('Priya Nair'), findsOneWidget);
        expect(find.text('Student'), findsOneWidget);
        expect(find.text('ID: STU-5502'), findsOneWidget);
        expect(find.text('Dept: Data Science'), findsOneWidget);

        // Send message as Teacher -> message card displays Teacher Name + Teacher badge ONLY
        await tester.enterText(
          find.byType(TextField),
          'Hi Priya, office hours start at 2 PM.',
        );
        await tester.tap(find.byTooltip('Send message'));
        await tester.pumpAndSettle();

        expect(
          find.text('Hi Priya, office hours start at 2 PM.'),
          findsOneWidget,
        );
        expect(find.text('Dr. Alan Turing'), findsOneWidget);
        expect(find.text('Teacher'), findsOneWidget);

        // Return to InboxScreen and verify Teachers / Students filter tabs
        await tester.pageBack();
        await tester.pumpAndSettle();

        expect(find.text('Prof. Deborah Stone'), findsOneWidget);
        expect(find.text('Priya Nair'), findsOneWidget);
        expect(find.text('ID: STU-5502'), findsOneWidget);
        expect(find.text('Dept: Data Science'), findsOneWidget);

        await tester.tap(find.widgetWithText(ChoiceChip, 'Teachers'));
        await tester.pumpAndSettle();
        expect(find.text('Prof. Deborah Stone'), findsOneWidget);
        expect(find.text('Priya Nair'), findsNothing);

        await tester.tap(find.widgetWithText(ChoiceChip, 'Students'));
        await tester.pumpAndSettle();
        expect(find.text('Priya Nair'), findsOneWidget);
        expect(find.text('Prof. Deborah Stone'), findsNothing);
      },
    );

    testWidgets(
      'renders InboxScreen cleanly on narrow 320px screen without overflow',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(640, 1360);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        final ProviderContainer container = ProviderContainer(
          overrides: [
            preferencesServiceProvider.overrideWithValue(
              PreferencesService(prefs),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const UniSphereApp(),
          ),
        );
        await tester.pumpAndSettle();

        unawaited(container.read(appRouterProvider).push(AppRoutes.messages));
        await tester.pumpAndSettle();

        expect(find.text('Messages'), findsOneWidget);
        expect(find.text('My Chat Identity'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
