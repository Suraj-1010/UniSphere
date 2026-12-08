import 'package:unisphere/features/skill_exchange/domain/entities/skill_entities.dart';

/// Repository contract for Module 6: Student Skill Exchange (`skills` and
/// `skill_requests`).
abstract interface class SkillExchangeRepository {
  bool get isCloudBacked;
  String get activeUserId;
  String get activeUserName;

  Future<List<SkillProfileEntity>> fetchSkillProfiles();
  Future<SkillProfileEntity> upsertSkillProfile(SkillProfileEntity profile);

  Future<List<SkillRequestEntity>> fetchSkillRequests();
  Future<SkillRequestEntity> sendSkillRequest(SkillRequestEntity request);
  Future<SkillRequestEntity> updateSkillRequest(SkillRequestEntity request);
}
