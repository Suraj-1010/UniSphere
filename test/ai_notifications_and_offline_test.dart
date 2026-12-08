import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/core/services/environment_service.dart';
import 'package:unisphere/core/services/local_notification_service.dart';
import 'package:unisphere/core/services/offline_sync_service.dart';
import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/features/academic/data/academic_repository_impl.dart';
import 'package:unisphere/features/academic/domain/entities/assignment_entity.dart';
import 'package:unisphere/features/academic/domain/entities/class_schedule_entity.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';
import 'package:unisphere/features/academic/presentation/providers/academic_providers.dart';
import 'package:unisphere/features/ai_assistant/data/ai_assistant_repository_impl.dart';
import 'package:unisphere/features/ai_assistant/domain/ai_assistant_repository.dart';
import 'package:unisphere/features/ai_assistant/domain/entities/ai_entities.dart';
import 'package:unisphere/features/ai_assistant/presentation/providers/ai_assistant_providers.dart';
import 'package:unisphere/features/ai_assistant/presentation/screens/ai_assistant_screen.dart';
import 'package:unisphere/features/examination/domain/entities/exam_entities.dart';
import 'package:unisphere/features/examination/presentation/providers/examination_providers.dart';
import 'package:unisphere/features/notifications/domain/entities/notification_entities.dart';
import 'package:unisphere/features/notifications/presentation/providers/notifications_providers.dart';
import 'package:unisphere/features/notifications/presentation/screens/notifications_screen.dart';
import 'package:unisphere/features/profile/presentation/screens/settings_screen.dart';
import 'package:unisphere/features/study/data/study_repository_impl.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';
import 'package:unisphere/features/study/presentation/providers/study_providers.dart';

class _RecordingNotificationService extends LocalNotificationService {
  final List<String> deliveredTitles = <String>[];

  @override
  Future<void> ensureInitialized() async {}

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<void> showLocalAlert({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    deliveredTitles.add(title);
  }
}

class _StubQuizAiRepository implements AiAssistantRepository {
  @override
  int get dailyRequestLimit => 30;

  @override
  bool get isCloudProxyAvailable => true;

  @override
  Future<int> getRemainingDailyQuota() async => 29;

  @override
  Future<AiAssistantResponse> sendPrompt({
    required String prompt,
    required AiRequestMode mode,
    StudentAcademicContext? context,
    String? previousInteractionId,
  }) async {
    final QuizEntity generated = QuizEntity(
      id: 'ai-quiz-1',
      userId: 'local',
      courseName: 'Python CS101',
      title: 'Python Recursion Quiz',
      sourceType: QuizSourceType.aiGenerated,
      createdAt: DateTime(2026, 12, 1),
      questions: const <QuizQuestionEntity>[
        QuizQuestionEntity(
          id: 'q-1',
          quizId: 'ai-quiz-1',
          userId: 'local',
          sortOrder: 0,
          questionText: 'What prevents infinite recursion?',
          options: <String>[
            'A base case',
            'A global variable',
            'An infinite loop',
            'A syntax error',
          ],
          correctOptionIndex: 0,
          explanation: 'Every recursive function needs a terminating base case.',
        ),
      ],
    );
    return AiAssistantResponse(
      reply: 'Generated a Python recursion practice quiz for you!',
      interactionId: 'ix-123',
      generatedQuiz: generated,
    );
  }
}

void main() {
  group('Phase 7: AI Student Assistant', () {
    test(
      'enforces daily quota decrement, 2s rate-limit guard, and context-aware study planning',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        final HybridAiAssistantRepository repo = HybridAiAssistantRepository(
          prefs: prefs,
          activeUserId: 'student-1',
        );

        expect(repo.isCloudProxyAvailable, isFalse);
        expect(await repo.getRemainingDailyQuota(), equals(30));

        final StudentAcademicContext context = StudentAcademicContext(
          courses: const <CourseEntity>[
            CourseEntity(
              id: 'c1',
              userId: 'student-1',
              courseCode: 'CS301',
              name: 'Algorithms',
              credits: 4.0,
              professorName: 'Dr. Knuth',
            ),
          ],
          schedules: const <ClassScheduleEntity>[],
          pendingAssignments: <AssignmentEntity>[
            AssignmentEntity(
              id: 'a1',
              userId: 'student-1',
              courseId: 'c1',
              courseName: 'Algorithms',
              title: 'Dynamic Programming Midterm',
              dueDate: DateTime.now().add(const Duration(days: 2)),
              isExam: true,
            ),
          ],
          attendancePercentage: 92.5,
          todayStudyMinutes: 45,
          weekStudyMinutes: 210,
          dailyStudyGoalMinutes: 120,
        );

        final AiAssistantResponse planResponse = await repo.sendPrompt(
          prompt: 'Create a study plan for my exams',
          mode: AiRequestMode.studyPlan,
          context: context,
        );

        expect(planResponse.isLocalContextFallback, isTrue);
        expect(planResponse.suggestedTasks, isNotEmpty);
        expect(
          planResponse.suggestedTasks.first.title,
          contains('Dynamic Programming Midterm'),
        );
        expect(await repo.getRemainingDailyQuota(), equals(29));

        // Immediate second request within 2 seconds triggers rate-limit guard
        await expectLater(
          repo.sendPrompt(
            prompt: 'Another rapid prompt',
            mode: AiRequestMode.chat,
          ),
          throwsA(
            isA<AppException>().having(
              (AppException e) => e.code,
              'code',
              equals('rate_limited'),
            ),
          ),
        );
      },
    );

    testWidgets(
      'imports AI study-plan tasks into Study Planner and saves AI-generated quizzes',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final SharedPreferences prefs = await SharedPreferences.getInstance();

        // 1. Verify Study Plan 1-tap import into studyPlannerProvider
        late WidgetRef capturedRef;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              preferencesServiceProvider.overrideWithValue(
                PreferencesService(prefs),
              ),
            ],
            child: MaterialApp(
              home: Consumer(
                builder: (BuildContext context, WidgetRef ref, _) {
                  capturedRef = ref;
                  return const AiAssistantScreen();
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Academic Assistance Notice'), findsOneWidget);
        expect(find.text('Create exam study plan'), findsOneWidget);

        await tester.tap(find.text('Create exam study plan'));
        await tester.pumpAndSettle();

        final Finder addTasksButton = find.textContaining(
          'Tasks to Study Planner',
        );
        expect(addTasksButton, findsOneWidget);

        await tester.tap(addTasksButton);
        await tester.pumpAndSettle();

        expect(capturedRef.read(studyPlannerProvider).value, isNotEmpty);
      },
    );

    testWidgets(
      'renders AI-generated quiz and saves to Examination Center',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        late WidgetRef capturedRef;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              preferencesServiceProvider.overrideWithValue(
                PreferencesService(prefs),
              ),
              aiAssistantRepositoryProvider.overrideWithValue(
                _StubQuizAiRepository(),
              ),
            ],
            child: MaterialApp(
              home: Consumer(
                builder: (BuildContext context, WidgetRef ref, _) {
                  capturedRef = ref;
                  return const AiAssistantScreen();
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Generate Python quiz'));
        await tester.pumpAndSettle();

        expect(
          find.text('Save "Python Recursion Quiz" & Practice'),
          findsOneWidget,
        );

        final QuizEntity saved = await capturedRef
            .read(quizzesProvider.notifier)
            .saveQuiz(
              capturedRef
                  .read(aiConversationProvider)
                  .messages
                  .last
                  .generatedQuiz!,
            );
        expect(saved.sourceType, equals(QuizSourceType.aiGenerated));
        expect(saved.questions.length, equals(1));
      },
    );
  });

  group('Phase 8: Smart Notifications & Offline Sync', () {
    test(
      'EnvironmentConfig enforces HTTPS transport for production endpoints',
      () {
        expect(
          EnvironmentConfig.isSecureEndpointUrl(
            'https://xyzcompany.supabase.co',
          ),
          isTrue,
        );
        expect(
          EnvironmentConfig.isSecureEndpointUrl('http://localhost:54321'),
          isTrue,
        );
        expect(
          EnvironmentConfig.isSecureEndpointUrl(
            'http://insecure.example.com/api',
          ),
          isFalse,
        );
        expect(EnvironmentConfig.isSecureEndpointUrl(''), isFalse);
      },
    );

    test(
      'OfflineSyncController resolves conflicts deterministically via Last-Write-Wins timestamps',
      () {
        final DateTime t1 = DateTime(2026, 12, 1, 9, 0);
        final DateTime t2 = DateTime(2026, 12, 1, 10, 30);

        expect(
          OfflineSyncController.shouldLocalWinConflict(
            localUpdatedAt: t1,
            remoteUpdatedAt: null,
          ),
          isTrue,
        );
        expect(
          OfflineSyncController.shouldLocalWinConflict(
            localUpdatedAt: t2,
            remoteUpdatedAt: t1,
          ),
          isTrue,
        );
        expect(
          OfflineSyncController.shouldLocalWinConflict(
            localUpdatedAt: t1,
            remoteUpdatedAt: t1,
          ),
          isTrue,
        );
        expect(
          OfflineSyncController.shouldLocalWinConflict(
            localUpdatedAt: t1,
            remoteUpdatedAt: t2,
          ),
          isFalse,
        );
      },
    );

    test(
      'generates smart class/assignment/exam reminders respecting category preferences',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        final LocalAcademicRepository academicRepo = LocalAcademicRepository(
          prefs,
        );
        final DateTime now = DateTime.now();

        await academicRepo.saveCourse(
          const CourseEntity(
            id: 'c-1',
            userId: 'local',
            courseCode: 'MATH201',
            name: 'Linear Algebra',
            credits: 3.0,
            professorName: 'Prof. Strang',
          ),
        );
        await academicRepo.saveSchedule(
          ClassScheduleEntity(
            id: 's-today',
            userId: 'local',
            courseId: 'c-1',
            courseName: 'Linear Algebra',
            professorName: 'Prof. Strang',
            classroom: 'Room 4B',
            dayOfWeek: now.weekday,
            startMinutes: 600,
            endMinutes: 660,
          ),
        );
        await academicRepo.saveAssignment(
          AssignmentEntity(
            id: 'a-due',
            userId: 'local',
            courseId: 'c-1',
            courseName: 'Linear Algebra',
            title: 'Eigenvalues Problem Set',
            dueDate: now.add(const Duration(hours: 24)),
            isExam: false,
          ),
        );
        await academicRepo.saveAssignment(
          AssignmentEntity(
            id: 'e-due',
            userId: 'local',
            courseId: 'c-1',
            courseName: 'Linear Algebra',
            title: 'Matrix Decomposition Exam',
            dueDate: now.add(const Duration(days: 3)),
            isExam: true,
          ),
        );

        final _RecordingNotificationService fakeOs =
            _RecordingNotificationService();
        final ProviderContainer container = ProviderContainer(
          overrides: [
            preferencesServiceProvider.overrideWithValue(
              PreferencesService(prefs),
            ),
            localNotificationServiceProvider.overrideWithValue(fakeOs),
          ],
        );
        addTearDown(container.dispose);

        // Disable class reminders before generating
        await container
            .read(notificationPreferencesProvider.notifier)
            .toggleCategory(NotificationCategory.classes);

        // Ensure academic providers load before scanning
        await container.read(schedulesProvider.future);
        await container.read(assignmentsProvider.future);
        await container.read(notificationsListProvider.future);

        final int created = await container
            .read(notificationsListProvider.notifier)
            .generateSmartReminders();

        // Only assignment + exam created (classes was toggled off)
        expect(created, equals(2));
        expect(container.read(unreadNotificationCountProvider), equals(2));
        expect(fakeOs.deliveredTitles.length, equals(2));

        await container.read(notificationsListProvider.notifier).markAllRead();
        expect(container.read(unreadNotificationCountProvider), equals(0));
      },
    );

    testWidgets(
      'renders NotificationsScreen and SettingsScreen offline sync count without overflow',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(375, 812));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        final LocalStudyRepository studyRepo = LocalStudyRepository(prefs);
        await studyRepo.saveNote(
          StudyNoteEntity(
            id: 'offline-note-1',
            userId: 'local',
            subjectName: 'Physics',
            title: 'Thermodynamics Laws',
            content: 'Entropy never decreases in an isolated system.',
            updatedAt: DateTime(2026, 12, 1),
            isSynced: false,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              preferencesServiceProvider.overrideWithValue(
                PreferencesService(prefs),
              ),
              localNotificationServiceProvider.overrideWithValue(
                _RecordingNotificationService(),
              ),
            ],
            child: const MaterialApp(home: SettingsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Offline Storage & Cloud Sync'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        expect(find.text('Local Cache & Conflict Guard'), findsOneWidget);
        expect(find.text('Pending local records: 1'), findsOneWidget);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              preferencesServiceProvider.overrideWithValue(
                PreferencesService(prefs),
              ),
              localNotificationServiceProvider.overrideWithValue(
                _RecordingNotificationService(),
              ),
            ],
            child: const MaterialApp(home: NotificationsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Notifications'), findsOneWidget);
        expect(find.text('You are all caught up'), findsOneWidget);
      },
    );
  });
}
