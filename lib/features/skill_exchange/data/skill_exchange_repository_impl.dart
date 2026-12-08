import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/features/skill_exchange/domain/entities/skill_entities.dart';
import 'package:unisphere/features/skill_exchange/domain/skill_exchange_repository.dart';

/// Cloud-backed [SkillExchangeRepository] persisting `skills` & `skill_requests`.
class SupabaseSkillExchangeRepository implements SkillExchangeRepository {
  const SupabaseSkillExchangeRepository({
    required this.client,
    required this.prefs,
    required this.activeUserId,
    required this.activeUserName,
  });

  final SupabaseClient client;
  final SharedPreferences prefs;

  @override
  final String activeUserId;

  @override
  final String activeUserName;

  @override
  bool get isCloudBacked => true;

  @override
  Future<List<SkillProfileEntity>> fetchSkillProfiles() async {
    try {
      final List<Map<String, dynamic>> rows = await client
          .from('skills')
          .select()
          .order('updated_at', ascending: false);
      return rows
          .map(
            (Map<String, dynamic> r) =>
                SkillProfileEntity.fromJson(r, syncedOverride: true),
          )
          .toList();
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not load skill directory (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<SkillProfileEntity> upsertSkillProfile(
    SkillProfileEntity profile,
  ) async {
    try {
      final Map<String, dynamic> payload = profile
          .copyWith(isSynced: true)
          .toJson()
        ..remove('is_synced')
        ..['user_id'] = activeUserId;
      final Map<String, dynamic> saved = await client
          .from('skills')
          .upsert(payload, onConflict: 'user_id')
          .select()
          .single();
      return SkillProfileEntity.fromJson(saved, syncedOverride: true);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not save skill profile (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<List<SkillRequestEntity>> fetchSkillRequests() async {
    final List<Map<String, dynamic>> rows = await client
        .from('skill_requests')
        .select()
        .or('sender_id.eq.$activeUserId,recipient_id.eq.$activeUserId')
        .order('created_at', ascending: false);
    return rows
        .map(
          (Map<String, dynamic> r) =>
              SkillRequestEntity.fromJson(r, syncedOverride: true),
        )
        .toList();
  }

  @override
  Future<SkillRequestEntity> sendSkillRequest(
    SkillRequestEntity request,
  ) async {
    final Map<String, dynamic> payload = request.toJson()
      ..remove('is_synced')
      ..['sender_id'] = activeUserId;
    final Map<String, dynamic> saved = await client
        .from('skill_requests')
        .insert(payload)
        .select()
        .single();
    return SkillRequestEntity.fromJson(saved, syncedOverride: true);
  }

  @override
  Future<SkillRequestEntity> updateSkillRequest(
    SkillRequestEntity request,
  ) async {
    final Map<String, dynamic> payload = request.toJson()..remove('is_synced');
    final Map<String, dynamic> saved = await client
        .from('skill_requests')
        .update(payload)
        .eq('id', request.id)
        .select()
        .single();
    return SkillRequestEntity.fromJson(saved, syncedOverride: true);
  }
}

/// Local-persistence [SkillExchangeRepository] backed by [SharedPreferences].
class LocalSkillExchangeRepository implements SkillExchangeRepository {
  const LocalSkillExchangeRepository(this._prefs);

  final SharedPreferences _prefs;

  static const String _profilesKey = 'unisphere.local.skills.profiles';
  static const String _requestsKey = 'unisphere.local.skills.requests';

  @override
  bool get isCloudBacked => false;

  @override
  String get activeUserId => 'local';

  @override
  String get activeUserName => 'Local Student';

  @override
  Future<List<SkillProfileEntity>> fetchSkillProfiles() async {
    final String? raw = _prefs.getString(_profilesKey);
    if (raw == null || raw.isEmpty) {
      return <SkillProfileEntity>[];
    }
    final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
    return list
        .map(
          (dynamic e) => SkillProfileEntity.fromJson(
            e as Map<String, dynamic>,
            syncedOverride: false,
          ),
        )
        .toList();
  }

  @override
  Future<SkillProfileEntity> upsertSkillProfile(
    SkillProfileEntity profile,
  ) async {
    final SkillProfileEntity stored = profile.copyWith(isSynced: false);
    final List<SkillProfileEntity> current = await fetchSkillProfiles();
    final int idx = current.indexWhere((p) => p.userId == stored.userId);
    if (idx >= 0) {
      current[idx] = stored;
    } else {
      current.insert(0, stored);
    }
    await _prefs.setString(
      _profilesKey,
      jsonEncode(current.map((e) => e.toJson()).toList()),
    );
    return stored;
  }

  @override
  Future<List<SkillRequestEntity>> fetchSkillRequests() async {
    final String? raw = _prefs.getString(_requestsKey);
    if (raw == null || raw.isEmpty) {
      return <SkillRequestEntity>[];
    }
    final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
    return list
        .map(
          (dynamic e) => SkillRequestEntity.fromJson(
            e as Map<String, dynamic>,
            syncedOverride: false,
          ),
        )
        .toList();
  }

  @override
  Future<SkillRequestEntity> sendSkillRequest(
    SkillRequestEntity request,
  ) async {
    final SkillRequestEntity stored = request.copyWith(isSynced: false);
    final List<SkillRequestEntity> current = await fetchSkillRequests();
    current.insert(0, stored);
    await _prefs.setString(
      _requestsKey,
      jsonEncode(current.map((e) => e.toJson()).toList()),
    );
    return stored;
  }

  @override
  Future<SkillRequestEntity> updateSkillRequest(
    SkillRequestEntity request,
  ) async {
    final SkillRequestEntity stored = request.copyWith(isSynced: false);
    final List<SkillRequestEntity> current = await fetchSkillRequests();
    final int idx = current.indexWhere((r) => r.id == stored.id);
    if (idx >= 0) {
      current[idx] = stored;
    }
    await _prefs.setString(
      _requestsKey,
      jsonEncode(current.map((e) => e.toJson()).toList()),
    );

    // Update recipient average rating when a completed session is rated
    if (stored.rating != null) {
      final List<SkillProfileEntity> profiles = await fetchSkillProfiles();
      final int pIdx = profiles.indexWhere(
        (SkillProfileEntity p) => p.userId == stored.recipientId,
      );
      if (pIdx >= 0) {
        final SkillProfileEntity target = profiles[pIdx];
        final int nextCount = target.ratingCount + 1;
        final double nextAvg =
            ((target.ratingAverage * target.ratingCount) + stored.rating!) /
            nextCount;
        profiles[pIdx] = target.copyWith(
          ratingAverage: nextAvg,
          ratingCount: nextCount,
        );
        await _prefs.setString(
          _profilesKey,
          jsonEncode(profiles.map((e) => e.toJson()).toList()),
        );
      }
    }
    return stored;
  }
}
