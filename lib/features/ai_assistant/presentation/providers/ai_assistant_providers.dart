import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:unisphere/core/services/environment_service.dart';
import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/services/supabase_service.dart';
import 'package:unisphere/features/academic/domain/entities/assignment_entity.dart';
import 'package:unisphere/features/academic/domain/entities/class_schedule_entity.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';
import 'package:unisphere/features/academic/presentation/providers/academic_providers.dart';
import 'package:unisphere/features/ai_assistant/data/ai_assistant_repository_impl.dart';
import 'package:unisphere/features/ai_assistant/domain/ai_assistant_repository.dart';
import 'package:unisphere/features/ai_assistant/domain/entities/ai_entities.dart';
import 'package:unisphere/features/authentication/domain/entities/auth_user_entity.dart';
import 'package:unisphere/features/authentication/presentation/providers/auth_providers.dart';
import 'package:unisphere/features/profile/presentation/providers/user_preferences_provider.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';
import 'package:unisphere/features/study/presentation/providers/study_providers.dart';
import 'package:uuid/uuid.dart';

final Provider<AiAssistantRepository> aiAssistantRepositoryProvider =
    Provider<AiAssistantRepository>((Ref ref) {
  final SharedPreferences prefs = ref
      .watch(preferencesServiceProvider)
      .sharedPreferences;
  final SupabaseClient? client = ref.watch(supabaseClientProvider);
  final AuthSessionUser? user = ref.watch(currentAuthUserProvider);
  final EnvironmentConfig env = ref.watch(environmentConfigProvider);

  return HybridAiAssistantRepository(
    prefs: prefs,
    activeUserId: user?.id ?? 'local',
    supabaseClient: client,
    customApiBaseUrl: env.aiApiBaseUrl,
  );
});

/// Builds authorized student academic context dynamically from live providers.
final Provider<StudentAcademicContext> studentAcademicContextProvider =
    Provider<StudentAcademicContext>((Ref ref) {
  final List<CourseEntity> courses =
      ref.watch(coursesProvider).value ?? const <CourseEntity>[];
  final List<ClassScheduleEntity> schedules =
      ref.watch(schedulesProvider).value ?? const <ClassScheduleEntity>[];
  final List<AssignmentEntity> pending =
      (ref.watch(assignmentsProvider).value ?? const <AssignmentEntity>[])
          .where((AssignmentEntity a) => !a.isCompleted)
          .toList();
  final double? attendancePct = ref
      .watch(overallAttendanceStatsProvider)
      .percentage;
  final StudyAnalyticsSummary study = ref.watch(studyAnalyticsProvider);
  final int goal = ref.watch(userPreferencesProvider).dailyStudyGoalMinutes;

  return StudentAcademicContext(
    courses: courses,
    schedules: schedules,
    pendingAssignments: pending,
    attendancePercentage: attendancePct,
    todayStudyMinutes: study.todayMinutes,
    weekStudyMinutes: study.weekTotalMinutes,
    dailyStudyGoalMinutes: goal,
  );
});

class AiConversationState {
  const AiConversationState({
    required this.messages,
    required this.isLoading,
    required this.remainingQuota,
    this.previousInteractionId,
    this.errorMessage,
  });

  final List<AiChatMessage> messages;
  final bool isLoading;
  final int remainingQuota;
  final String? previousInteractionId;
  final String? errorMessage;

  AiConversationState copyWith({
    List<AiChatMessage>? messages,
    bool? isLoading,
    int? remainingQuota,
    String? previousInteractionId,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AiConversationState(
      messages: messages ?? this.messages,
      isLoading: isLoading ?? this.isLoading,
      remainingQuota: remainingQuota ?? this.remainingQuota,
      previousInteractionId:
          previousInteractionId ?? this.previousInteractionId,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AiConversationNotifier extends Notifier<AiConversationState> {
  static const Uuid _uuid = Uuid();

  @override
  AiConversationState build() {
    final AiAssistantRepository repo = ref.watch(aiAssistantRepositoryProvider);
    Future<void>.microtask(() async {
      final int quota = await repo.getRemainingDailyQuota();
      state = state.copyWith(remainingQuota: quota);
    });
    return AiConversationState(
      messages: const <AiChatMessage>[],
      isLoading: false,
      remainingQuota: repo.dailyRequestLimit,
    );
  }

  Future<void> sendPrompt({
    required String prompt,
    required AiRequestMode mode,
    required bool includeStudentContext,
  }) async {
    final String trimmed = prompt.trim();
    if (trimmed.isEmpty || state.isLoading) {
      return;
    }

    final AiChatMessage userMsg = AiChatMessage(
      id: _uuid.v4(),
      isUser: true,
      text: trimmed,
      createdAt: DateTime.now(),
    );

    state = state.copyWith(
      messages: <AiChatMessage>[...state.messages, userMsg],
      isLoading: true,
      clearError: true,
    );

    try {
      final AiAssistantRepository repo = ref.read(
        aiAssistantRepositoryProvider,
      );
      final StudentAcademicContext? ctx = includeStudentContext
          ? ref.read(studentAcademicContextProvider)
          : null;

      final AiAssistantResponse res = await repo.sendPrompt(
        prompt: trimmed,
        mode: mode,
        context: ctx,
        previousInteractionId: state.previousInteractionId,
      );

      final int remaining = await repo.getRemainingDailyQuota();
      final AiChatMessage botMsg = AiChatMessage(
        id: _uuid.v4(),
        isUser: false,
        text: res.reply,
        createdAt: DateTime.now(),
        isLocalContextFallback: res.isLocalContextFallback,
        suggestedTasks: res.suggestedTasks,
        generatedQuiz: res.generatedQuiz,
      );

      state = state.copyWith(
        messages: <AiChatMessage>[...state.messages, botMsg],
        isLoading: false,
        remainingQuota: remaining,
        previousInteractionId: res.interactionId,
      );
    } catch (e) {
      final int remaining = await ref
          .read(aiAssistantRepositoryProvider)
          .getRemainingDailyQuota();
      state = state.copyWith(
        isLoading: false,
        remainingQuota: remaining,
        errorMessage: e.toString(),
      );
    }
  }
}

final NotifierProvider<AiConversationNotifier, AiConversationState>
aiConversationProvider =
    NotifierProvider<AiConversationNotifier, AiConversationState>(
      AiConversationNotifier.new,
    );
