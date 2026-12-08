import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/services/supabase_service.dart';
import 'package:unisphere/features/authentication/domain/entities/auth_user_entity.dart';
import 'package:unisphere/features/authentication/presentation/providers/auth_providers.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/profile/domain/entities/student_profile.dart';
import 'package:unisphere/features/profile/presentation/providers/profile_providers.dart';
import 'package:unisphere/features/skill_exchange/data/skill_exchange_repository_impl.dart';
import 'package:unisphere/features/skill_exchange/domain/entities/skill_entities.dart';
import 'package:unisphere/features/skill_exchange/domain/skill_exchange_repository.dart';

final Provider<SkillExchangeRepository> skillExchangeRepositoryProvider =
    Provider<SkillExchangeRepository>((Ref ref) {
  final SharedPreferences prefs = ref
      .watch(preferencesServiceProvider)
      .sharedPreferences;
  final SupabaseClient? client = ref.watch(supabaseClientProvider);
  final AuthSessionUser? user = ref.watch(currentAuthUserProvider);
  final StudentProfile? profile = ref
      .watch(currentStudentProfileProvider)
      .value;

  if (client != null && user != null) {
    final String name = (profile?.fullName.trim().isNotEmpty ?? false)
        ? profile!.fullName.trim()
        : (user.fullNameMetadata ?? 'Student');
    return SupabaseSkillExchangeRepository(
      client: client,
      prefs: prefs,
      activeUserId: user.id,
      activeUserName: name,
    );
  }
  return LocalSkillExchangeRepository(prefs);
});

class SkillProfilesNotifier extends AsyncNotifier<List<SkillProfileEntity>> {
  @override
  Future<List<SkillProfileEntity>> build() {
    return ref.watch(skillExchangeRepositoryProvider).fetchSkillProfiles();
  }

  Future<SkillProfileEntity> saveMySkillProfile(
    SkillProfileEntity profile,
  ) async {
    final SkillProfileEntity saved = await ref
        .read(skillExchangeRepositoryProvider)
        .upsertSkillProfile(profile);
    ref.invalidateSelf();
    await future;
    return saved;
  }
}

final AsyncNotifierProvider<SkillProfilesNotifier, List<SkillProfileEntity>>
skillProfilesProvider =
    AsyncNotifierProvider<SkillProfilesNotifier, List<SkillProfileEntity>>(
      SkillProfilesNotifier.new,
    );

final Provider<SkillProfileEntity?> mySkillProfileProvider =
    Provider<SkillProfileEntity?>((Ref ref) {
  final String myId = ref.watch(skillExchangeRepositoryProvider).activeUserId;
  final List<SkillProfileEntity> all =
      ref.watch(skillProfilesProvider).value ?? const <SkillProfileEntity>[];
  for (final SkillProfileEntity p in all) {
    if (p.userId == myId) {
      return p;
    }
  }
  return null;
});

final Provider<List<SkillMatchCandidate>> rankedSkillMatchesProvider =
    Provider<List<SkillMatchCandidate>>((Ref ref) {
  final SkillProfileEntity? me = ref.watch(mySkillProfileProvider);
  final List<SkillProfileEntity> all =
      ref.watch(skillProfilesProvider).value ?? const <SkillProfileEntity>[];
  final String myId = ref.watch(skillExchangeRepositoryProvider).activeUserId;
  final Set<String> blockedIds = ref.watch(blockedUserIdsProvider);

  return SkillMatcher.rankCandidates(
    myProfile: me,
    allProfiles: all,
    myUserId: myId,
    blockedUserIds: blockedIds,
  );
});

class SkillRequestsNotifier extends AsyncNotifier<List<SkillRequestEntity>> {
  @override
  Future<List<SkillRequestEntity>> build() {
    return ref.watch(skillExchangeRepositoryProvider).fetchSkillRequests();
  }

  Future<SkillRequestEntity> sendRequest(SkillRequestEntity request) async {
    final SkillRequestEntity saved = await ref
        .read(skillExchangeRepositoryProvider)
        .sendSkillRequest(request);
    ref.invalidateSelf();
    await future;
    return saved;
  }

  Future<SkillRequestEntity> updateRequest(SkillRequestEntity request) async {
    final SkillRequestEntity saved = await ref
        .read(skillExchangeRepositoryProvider)
        .updateSkillRequest(request);
    ref.invalidateSelf();
    ref.invalidate(skillProfilesProvider);
    await future;
    return saved;
  }
}

final AsyncNotifierProvider<SkillRequestsNotifier, List<SkillRequestEntity>>
skillRequestsProvider =
    AsyncNotifierProvider<SkillRequestsNotifier, List<SkillRequestEntity>>(
      SkillRequestsNotifier.new,
    );
