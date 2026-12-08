import 'package:unisphere/features/academic/domain/entities/assignment_entity.dart';
import 'package:unisphere/features/academic/domain/entities/class_schedule_entity.dart';
import 'package:unisphere/features/academic/domain/entities/course_entity.dart';
import 'package:unisphere/features/examination/domain/entities/exam_entities.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';

enum AiRequestMode {
  chat('chat', 'Explain & Ask'),
  studyPlan('study_plan', 'Study Plan'),
  quiz('quiz', 'Generate Quiz'),
  summary('summary', 'My Progress');

  const AiRequestMode(this.apiValue, this.label);

  final String apiValue;
  final String label;
}

/// Authorized snapshot of student academic records shared optionally with the
/// AI Assistant for context-aware planning.
class StudentAcademicContext {
  const StudentAcademicContext({
    required this.courses,
    required this.schedules,
    required this.pendingAssignments,
    required this.attendancePercentage,
    required this.todayStudyMinutes,
    required this.weekStudyMinutes,
    required this.dailyStudyGoalMinutes,
  });

  final List<CourseEntity> courses;
  final List<ClassScheduleEntity> schedules;
  final List<AssignmentEntity> pendingAssignments;
  final double? attendancePercentage;
  final int todayStudyMinutes;
  final int weekStudyMinutes;
  final int dailyStudyGoalMinutes;

  String toPromptSummary() {
    final StringBuffer buf = StringBuffer();
    buf.writeln(
      'Courses (${courses.length}): ${courses.isEmpty ? "None" : courses.map((CourseEntity c) => c.displayTitle).join(", ")}',
    );
    buf.writeln(
      'Pending Deadlines (${pendingAssignments.length}): ${pendingAssignments.isEmpty ? "None" : pendingAssignments.take(8).map((AssignmentEntity a) => "${a.title} (${a.courseName}, due ${a.dueDate.toIso8601String().split("T").first}${a.isExam ? ", EXAM" : ""})").join("; ")}',
    );
    buf.writeln(
      'Weekly Classes (${schedules.length}): ${schedules.isEmpty ? "None" : schedules.map((ClassScheduleEntity s) => "${s.shortDayName} ${s.formattedTimeRange} ${s.courseName}").join("; ")}',
    );
    buf.writeln(
      'Attendance: ${attendancePercentage != null ? "${attendancePercentage!.toStringAsFixed(1)}%" : "Not recorded"}',
    );
    buf.writeln(
      'Study Time: Today ${todayStudyMinutes}m / ${dailyStudyGoalMinutes}m goal; 7-Day Total ${weekStudyMinutes}m.',
    );
    return buf.toString();
  }
}

class AiChatMessage {
  const AiChatMessage({
    required this.id,
    required this.isUser,
    required this.text,
    required this.createdAt,
    this.isLocalContextFallback = false,
    this.suggestedTasks = const <StudyPlanTask>[],
    this.generatedQuiz,
  });

  final String id;
  final bool isUser;
  final String text;
  final DateTime createdAt;
  final bool isLocalContextFallback;
  final List<StudyPlanTask> suggestedTasks;
  final QuizEntity? generatedQuiz;
}

class AiAssistantResponse {
  const AiAssistantResponse({
    required this.reply,
    this.interactionId,
    this.isLocalContextFallback = false,
    this.suggestedTasks = const <StudyPlanTask>[],
    this.generatedQuiz,
  });

  final String reply;
  final String? interactionId;
  final bool isLocalContextFallback;
  final List<StudyPlanTask> suggestedTasks;
  final QuizEntity? generatedQuiz;
}
