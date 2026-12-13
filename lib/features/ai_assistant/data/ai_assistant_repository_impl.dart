import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/features/academic/domain/entities/assignment_entity.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';
import 'package:unisphere/features/ai_assistant/domain/ai_assistant_repository.dart';
import 'package:unisphere/features/ai_assistant/domain/entities/ai_entities.dart';
import 'package:unisphere/features/examination/domain/entities/exam_entities.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';
import 'package:uuid/uuid.dart';

/// Secure backend-proxied [AiAssistantRepository] with client-side rate-limit
/// protection and deterministic local academic-data analysis when cloud AI
/// Edge Functions are not yet connected.
class HybridAiAssistantRepository implements AiAssistantRepository {
  HybridAiAssistantRepository({
    required this.prefs,
    required this.activeUserId,
    this.supabaseClient,
    this.customApiBaseUrl = '',
  });

  static const Uuid _uuid = Uuid();
  static const int _dailyQuota = 30;

  final SharedPreferences prefs;
  final String activeUserId;
  final SupabaseClient? supabaseClient;
  final String customApiBaseUrl;

  DateTime? _lastRequestAt;

  @override
  int get dailyRequestLimit => _dailyQuota;

  @override
  bool get isCloudProxyAvailable =>
      (supabaseClient != null && activeUserId != 'local') ||
      customApiBaseUrl.trim().isNotEmpty;

  String get _quotaStorageKey {
    final DateTime now = DateTime.now();
    final String day =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    return 'unisphere.ai.quota.$activeUserId.$day';
  }

  @override
  Future<int> getRemainingDailyQuota() async {
    final int used = prefs.getInt(_quotaStorageKey) ?? 0;
    return (_dailyQuota - used).clamp(0, _dailyQuota);
  }

  Future<void> _consumeQuotaAndCheckRateLimit() async {
    final DateTime now = DateTime.now();
    if (_lastRequestAt != null &&
        now.difference(_lastRequestAt!) < const Duration(seconds: 2)) {
      throw const AppException(
        code: 'rate_limited',
        message: 'Please wait a moment before sending another AI request.',
      );
    }
    final int remaining = await getRemainingDailyQuota();
    if (remaining <= 0) {
      throw const AppException(
        code: 'quota_exceeded',
        message: 'Daily AI request limit reached (30/day). Resets tomorrow.',
      );
    }
    final int used = prefs.getInt(_quotaStorageKey) ?? 0;
    await prefs.setInt(_quotaStorageKey, used + 1);
    _lastRequestAt = now;
  }

  @override
  Future<AiAssistantResponse> sendPrompt({
    required String prompt,
    required AiRequestMode mode,
    StudentAcademicContext? context,
    String? previousInteractionId,
  }) async {
    final String trimmed = prompt.trim();
    if (trimmed.isEmpty) {
      throw const AppException(
        code: 'empty_prompt',
        message: 'Enter a question or topic first.',
      );
    }

    await _consumeQuotaAndCheckRateLimit();

    if (isCloudProxyAvailable) {
      return _invokeSecuredBackend(
        prompt: trimmed,
        mode: mode,
        context: context,
        previousInteractionId: previousInteractionId,
      );
    }

    return _buildLocalContextAssistance(
      prompt: trimmed,
      mode: mode,
      context: context,
    );
  }

  Future<AiAssistantResponse> _invokeSecuredBackend({
    required String prompt,
    required AiRequestMode mode,
    StudentAcademicContext? context,
    String? previousInteractionId,
  }) async {
    final Map<String, dynamic> requestBody = <String, dynamic>{
      'mode': mode.apiValue,
      'prompt': prompt,
      if (context != null) 'studentContext': context.toPromptSummary(),
      'previousInteractionId': ?previousInteractionId,
    };

    try {
      Map<String, dynamic> data;
      if (customApiBaseUrl.trim().isNotEmpty) {
        final Uri endpoint = Uri.parse(customApiBaseUrl.trim());
        final String? accessToken =
            supabaseClient?.auth.currentSession?.accessToken;
        final Map<String, String> headers = <String, String>{
          'Content-Type': 'application/json',
          if (accessToken != null && accessToken.isNotEmpty)
            'Authorization': 'Bearer $accessToken',
        };
        final http.Response res = await http
            .post(
              endpoint,
              headers: headers,
              body: jsonEncode(requestBody),
            )
            .timeout(const Duration(seconds: 30));
        if (res.statusCode >= 400) {
          String detail = 'AI proxy error (HTTP ${res.statusCode}).';
          try {
            final Object? errJson = jsonDecode(res.body);
            if (errJson is Map<String, dynamic> && errJson['error'] != null) {
              detail = errJson['error'].toString();
            }
          } catch (_) {
            // Preserve default HTTP status message.
          }
          throw AppException(code: '${res.statusCode}', message: detail);
        }
        data = jsonDecode(res.body) as Map<String, dynamic>;
      } else {
        final FunctionResponse res = await supabaseClient!.functions.invoke(
          'ai-assistant',
          body: requestBody,
        );
        if (res.status >= 400) {
          throw AppException(
            code: '${res.status}',
            message: 'AI backend returned HTTP ${res.status}.',
          );
        }
        data = res.data is String
            ? (jsonDecode(res.data as String) as Map<String, dynamic>)
            : (res.data as Map<String, dynamic>);
      }

      if (data['error'] != null) {
        throw AppException(message: data['error'].toString());
      }

      final List<StudyPlanTask> tasks =
          ((data['studyPlanTasks'] as List<dynamic>?) ?? const <dynamic>[])
              .map((dynamic t) {
                final Map<String, dynamic> m = t as Map<String, dynamic>;
                return StudyPlanTask(
                  id: _uuid.v4(),
                  title: (m['title'] as String?) ?? 'Study Block',
                  subjectName: (m['subjectName'] as String?) ?? 'General',
                  targetMinutes:
                      ((m['targetMinutes'] as num?)?.toInt() ?? 30).clamp(
                        10,
                        240,
                      ),
                );
              })
              .toList();

      QuizEntity? generatedQuiz;
      if (data['generatedQuiz'] is Map<String, dynamic>) {
        generatedQuiz = _parseGeneratedQuiz(
          data['generatedQuiz'] as Map<String, dynamic>,
        );
      }

      return AiAssistantResponse(
        reply: (data['reply'] as String?) ?? '',
        interactionId: data['interactionId'] as String?,
        suggestedTasks: tasks,
        generatedQuiz: generatedQuiz,
      );
    } on AppException {
      rethrow;
    } catch (e) {
      throw AppException(
        message:
            'Could not reach secured AI Edge Function. Deploy `supabase/functions/ai-assistant` (see docs/AI_ASSISTANT_SETUP.md).',
        cause: e,
      );
    }
  }

  QuizEntity _parseGeneratedQuiz(Map<String, dynamic> map) {
    final String quizId = _uuid.v4();
    final List<dynamic> rawQuestions =
        (map['questions'] as List<dynamic>?) ?? const <dynamic>[];
    final List<QuizQuestionEntity> questions = <QuizQuestionEntity>[];
    for (int i = 0; i < rawQuestions.length; i++) {
      final Map<String, dynamic> q = rawQuestions[i] as Map<String, dynamic>;
      final List<String> opts =
          ((q['options'] as List<dynamic>?) ?? const <dynamic>[])
              .map((dynamic e) => e.toString())
              .toList();
      if (opts.length >= 2) {
        questions.add(
          QuizQuestionEntity(
            id: _uuid.v4(),
            quizId: quizId,
            userId: activeUserId,
            sortOrder: i,
            questionText: (q['questionText'] as String?) ?? 'Question ${i + 1}',
            options: opts,
            correctOptionIndex: ((q['correctOptionIndex'] as num?)?.toInt() ?? 0)
                .clamp(0, opts.length - 1),
            explanation: (q['explanation'] as String?) ?? '',
          ),
        );
      }
    }

    return QuizEntity(
      id: quizId,
      userId: activeUserId,
      courseName: (map['courseName'] as String?) ?? 'AI Practice',
      title: (map['quizTitle'] as String?) ?? 'AI Generated Quiz',
      sourceType: QuizSourceType.aiGenerated,
      questions: questions,
      createdAt: DateTime.now(),
    );
  }

  /// Honest local academic-context analyzer used when the Supabase Edge
  /// Function is not yet connected—computes real answers & study plans from
  /// the student's actual on-device Academic & Study Hub records without
  /// pretending to be a cloud LLM.
  AiAssistantResponse _buildLocalContextAssistance({
    required String prompt,
    required AiRequestMode mode,
    StudentAcademicContext? context,
  }) {
    final String lower = prompt.toLowerCase();

    if (mode == AiRequestMode.studyPlan || lower.contains('study plan')) {
      final List<StudyPlanTask> tasks = <StudyPlanTask>[];
      final List<AssignmentEntity> pending =
          context?.pendingAssignments ?? const <AssignmentEntity>[];
      final List<CourseEntity> courses =
          context?.courses ?? const <CourseEntity>[];

      if (pending.isNotEmpty) {
        for (final AssignmentEntity item in pending.take(4)) {
          tasks.add(
            StudyPlanTask(
              id: _uuid.v4(),
              title: item.isExam
                  ? 'Active recall & practice test for ${item.title}'
                  : 'Complete draft & review for ${item.title}',
              subjectName: item.courseName,
              targetMinutes: item.isExam ? 50 : 35,
            ),
          );
        }
      } else if (courses.isNotEmpty) {
        for (final CourseEntity c in courses.take(3)) {
          tasks.add(
            StudyPlanTask(
              id: _uuid.v4(),
              title: 'Review lecture notes & flashcards (${c.name})',
              subjectName: c.name,
              targetMinutes: 30,
            ),
          );
        }
      } else {
        tasks.add(
          StudyPlanTask(
            id: _uuid.v4(),
            title: 'Focused Pomodoro session: $prompt',
            subjectName: 'General Study',
            targetMinutes: 25,
          ),
        );
      }

      return AiAssistantResponse(
        isLocalContextFallback: true,
        suggestedTasks: tasks,
        reply:
            'Built a ${tasks.length}-step study plan from your local academic deadlines. Tap "Add to Study Planner" below to schedule these blocks! (Deploy `supabase/functions/ai-assistant` with GEMINI_API_KEY for cloud Gemini 4 generative coaching.)',
      );
    }

    if (mode == AiRequestMode.summary ||
        lower.contains('assignment') ||
        lower.contains('timetable') ||
        lower.contains('progress')) {
      if (context == null) {
        return const AiAssistantResponse(
          isLocalContextFallback: true,
          reply:
              'Enable "Share My Academic Context" above so I can summarize your assignments, timetable, and study progress.',
        );
      }

      final DateTime weekLimit = DateTime.now().add(const Duration(days: 7));
      final List<AssignmentEntity> dueThisWeek = context.pendingAssignments
          .where((AssignmentEntity a) => a.dueDate.isBefore(weekLimit))
          .toList();

      final StringBuffer summary = StringBuffer()
        ..writeln('Here is your live academic snapshot:')
        ..writeln(
          '• Deadlines in the next 7 days (${dueThisWeek.length}): ${dueThisWeek.isEmpty ? "None due this week!" : dueThisWeek.map((AssignmentEntity a) => "${a.title} (${a.courseName})").join(", ")}',
        )
        ..writeln('• Weekly scheduled classes: ${context.schedules.length}')
        ..writeln(
          '• Attendance standing: ${context.attendancePercentage != null ? "${context.attendancePercentage!.toStringAsFixed(1)}%" : "No sessions logged yet"}',
        )
        ..writeln(
          '• Study progress: ${DateTimeFormatter.formatMinutesDuration(context.todayStudyMinutes)} today (${DateTimeFormatter.formatMinutesDuration(context.weekStudyMinutes)} over the last 7 days).',
        );

      return AiAssistantResponse(
        isLocalContextFallback: true,
        reply: summary.toString().trim(),
      );
    }

    return const AiAssistantResponse(
      isLocalContextFallback: true,
      reply:
          'Local Academic Context mode is active (no client-side API keys are stored in the app, per UniSphere security policy). Right now you can ask about your assignments, timetable, study progress, or generate a deadline-based study plan! To unlock open-ended Gemini 4 concept explanations and AI quiz generation, deploy `supabase/functions/ai-assistant` with your server-side `GEMINI_API_KEY` (see docs/AI_ASSISTANT_SETUP.md).',
    );
  }
}
