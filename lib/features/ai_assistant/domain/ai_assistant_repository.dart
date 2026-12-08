import 'package:unisphere/features/ai_assistant/domain/entities/ai_entities.dart';

/// Repository contract for Module 10: AI Student Assistant.
abstract interface class AiAssistantRepository {
  bool get isCloudProxyAvailable;
  int get dailyRequestLimit;

  Future<int> getRemainingDailyQuota();

  Future<AiAssistantResponse> sendPrompt({
    required String prompt,
    required AiRequestMode mode,
    StudentAcademicContext? context,
    String? previousInteractionId,
  });
}
