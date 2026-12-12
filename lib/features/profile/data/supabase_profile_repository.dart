import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:unisphere/core/constants/app_constants.dart';
import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/features/profile/domain/entities/student_profile.dart';
import 'package:unisphere/features/profile/domain/entities/university_entity.dart';
import 'package:unisphere/features/profile/domain/profile_repository.dart';
import 'package:unisphere/shared/models/social_models.dart';

/// Production [ProfileRepository] backed by PostgreSQL (`profiles`,
/// `universities`) and Supabase Storage (`avatars`).
class SupabaseProfileRepository implements ProfileRepository {
  const SupabaseProfileRepository(this._client);

  final SupabaseClient _client;

  static const Set<String> _allowedMimeTypes = <String>{
    'image/jpeg',
    'image/png',
    'image/webp',
  };

  @override
  Future<StudentProfile?> fetchMyProfile(String userId) async {
    try {
      final Map<String, dynamic>? row = await _client
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();

      if (row == null) {
        return null;
      }
      return _mapProfile(row);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not load your student profile (${e.message}).',
        cause: e,
      );
    } catch (e) {
      throw AppException(
        message: 'Could not load your student profile.',
        cause: e,
      );
    }
  }

  @override
  Future<StudentProfile> upsertMyProfile(StudentProfile profile) async {
    try {
      final Map<String, dynamic> payload = <String, dynamic>{
        'id': profile.id,
        'email': profile.email.trim(),
        'full_name': profile.fullName.trim(),
        'campus_role': profile.role.dbValue,
        'student_id_number': profile.role.isStudent
            ? _nullIfBlank(profile.studentIdNumber)
            : null,
        'avatar_url': _nullIfBlank(profile.avatarUrl),
        'bio': _nullIfBlank(profile.bio),
        'university_id': _nullIfBlank(profile.universityId),
        'university_name': _nullIfBlank(profile.universityName),
        'department': _nullIfBlank(profile.department),
        'course_program': _nullIfBlank(profile.courseProgram),
        'academic_year': profile.academicYear,
        'preferred_currency': profile.preferredCurrency.toUpperCase(),
        'is_onboarding_complete': profile.isOnboardingComplete,
      };

      final Map<String, dynamic> saved = await _client
          .from('profiles')
          .upsert(payload)
          .select()
          .single();

      return _mapProfile(saved);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not save your student profile (${e.message}).',
        cause: e,
      );
    } catch (e) {
      throw AppException(
        message: 'Failed to save student profile changes.',
        cause: e,
      );
    }
  }

  @override
  Future<String> uploadProfileAvatar({
    required String userId,
    required Uint8List bytes,
    required String fileExtension,
    required String mimeType,
  }) async {
    if (bytes.isEmpty) {
      throw const AppException(
        code: 'empty_file',
        message: 'Selected image file is empty.',
      );
    }
    if (bytes.lengthInBytes > AppConstants.maxAvatarBytes) {
      throw const AppException(
        code: 'file_too_large',
        message: 'Profile photo must be smaller than 5 MB.',
      );
    }
    final String normalizedMime = mimeType.toLowerCase();
    if (!_allowedMimeTypes.contains(normalizedMime)) {
      throw const AppException(
        code: 'unsupported_mime',
        message: 'Please choose a JPG, PNG, or WebP image.',
      );
    }

    final String safeExt = fileExtension
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
    final String ext = safeExt.isEmpty ? 'jpg' : safeExt;
    final String storagePath = '$userId/avatar.$ext';

    try {
      await _client.storage.from('avatars').uploadBinary(
            storagePath,
            bytes,
            fileOptions: FileOptions(
              upsert: true,
              contentType: normalizedMime,
            ),
          );

      final String publicUrl =
          _client.storage.from('avatars').getPublicUrl(storagePath);
      final int cacheBuster = DateTime.now().millisecondsSinceEpoch;
      return '$publicUrl?v=$cacheBuster';
    } on StorageException catch (e) {
      throw AppException(
        code: e.statusCode,
        message: 'Could not upload profile photo (${e.message}).',
        cause: e,
      );
    } catch (e) {
      throw AppException(
        message: 'Failed to upload profile photo.',
        cause: e,
      );
    }
  }

  @override
  Future<List<UniversityEntity>> searchUniversities({String query = ''}) async {
    try {
      final String trimmed = query.trim();
      PostgrestFilterBuilder<List<Map<String, dynamic>>> builder =
          _client.from('universities').select();

      if (trimmed.isNotEmpty) {
        builder = builder.ilike('name', '%$trimmed%');
      }

      final List<Map<String, dynamic>> rows =
          await builder.order('name', ascending: true).limit(30);

      return rows.map(_mapUniversity).toList();
    } catch (_) {
      // Non-fatal: users can always type any custom university name.
      return const <UniversityEntity>[];
    }
  }

  StudentProfile _mapProfile(Map<String, dynamic> row) {
    final CampusRole parsedRole = CampusRole.fromDb(
      row['campus_role'] as String?,
    );
    return StudentProfile(
      id: row['id'] as String,
      email: (row['email'] as String?) ?? '',
      fullName: (row['full_name'] as String?) ?? '',
      role: parsedRole,
      studentIdNumber: parsedRole.isStudent
          ? (row['student_id_number'] as String?)
          : null,
      avatarUrl: row['avatar_url'] as String?,
      bio: row['bio'] as String?,
      universityId: row['university_id'] as String?,
      universityName: row['university_name'] as String?,
      department: row['department'] as String?,
      courseProgram: row['course_program'] as String?,
      academicYear: (row['academic_year'] as num?)?.toInt(),
      preferredCurrency: (row['preferred_currency'] as String?) ?? 'USD',
      isOnboardingComplete: (row['is_onboarding_complete'] as bool?) ?? false,
      createdAt: row['created_at'] != null
          ? DateTime.tryParse(row['created_at'] as String)
          : null,
      updatedAt: row['updated_at'] != null
          ? DateTime.tryParse(row['updated_at'] as String)
          : null,
    );
  }

  UniversityEntity _mapUniversity(Map<String, dynamic> row) {
    return UniversityEntity(
      id: row['id'] as String,
      name: row['name'] as String,
      country: row['country'] as String,
      city: row['city'] as String?,
      domain: row['domain'] as String?,
      isVerified: (row['is_verified'] as bool?) ?? true,
    );
  }

  String? _nullIfBlank(String? value) {
    if (value == null) {
      return null;
    }
    final String trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

/// Safe fallback boundary when Supabase credentials are not yet configured.
class UnconfiguredProfileRepository implements ProfileRepository {
  const UnconfiguredProfileRepository();

  static const AppException _unconfiguredError = AppException(
    code: 'supabase_not_configured',
    message:
        'Supabase credentials are not configured yet. Add SUPABASE_URL and SUPABASE_ANON_KEY in .env.json.',
  );

  @override
  Future<StudentProfile?> fetchMyProfile(String userId) async => null;

  @override
  Future<StudentProfile> upsertMyProfile(StudentProfile profile) =>
      Future<StudentProfile>.error(_unconfiguredError);

  @override
  Future<String> uploadProfileAvatar({
    required String userId,
    required Uint8List bytes,
    required String fileExtension,
    required String mimeType,
  }) => Future<String>.error(_unconfiguredError);

  @override
  Future<List<UniversityEntity>> searchUniversities({String query = ''}) async =>
      const <UniversityEntity>[];
}
