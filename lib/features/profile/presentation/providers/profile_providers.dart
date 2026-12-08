import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:unisphere/core/services/supabase_service.dart';
import 'package:unisphere/features/authentication/domain/entities/auth_user_entity.dart';
import 'package:unisphere/features/authentication/presentation/providers/auth_providers.dart';
import 'package:unisphere/features/profile/data/supabase_profile_repository.dart';
import 'package:unisphere/features/profile/domain/entities/student_profile.dart';
import 'package:unisphere/features/profile/domain/entities/university_entity.dart';
import 'package:unisphere/features/profile/domain/profile_repository.dart';
import 'package:unisphere/features/profile/presentation/providers/user_preferences_provider.dart';

final Provider<ProfileRepository> profileRepositoryProvider =
    Provider<ProfileRepository>((Ref ref) {
  final SupabaseClient? client = ref.watch(supabaseClientProvider);
  if (client == null) {
    return const UnconfiguredProfileRepository();
  }
  return SupabaseProfileRepository(client);
});

/// Loads and manages the signed-in student's [StudentProfile].
///
/// Automatically provisions a fallback row if `auth.users` exists before the
/// database trigger runs or if an OAuth sign-in lacked academic metadata.
class CurrentStudentProfileNotifier extends AsyncNotifier<StudentProfile?> {
  @override
  Future<StudentProfile?> build() async {
    final AuthSessionUser? authUser = ref.watch(currentAuthUserProvider);
    if (authUser == null) {
      return null;
    }

    final ProfileRepository repo = ref.watch(profileRepositoryProvider);
    final StudentProfile? existing = await repo.fetchMyProfile(authUser.id);
    if (existing != null) {
      return existing;
    }

    final String currency = ref.read(userPreferencesProvider).currencyCode;
    final bool hasInitialAcademic =
        (authUser.fullNameMetadata ?? '').trim().isNotEmpty &&
        (authUser.universityMetadata ?? '').trim().isNotEmpty &&
        (authUser.courseMetadata ?? '').trim().isNotEmpty;

    final StudentProfile initial = StudentProfile(
      id: authUser.id,
      email: authUser.email,
      fullName: authUser.fullNameMetadata ?? '',
      avatarUrl: authUser.avatarUrlMetadata,
      universityName: authUser.universityMetadata,
      department: authUser.departmentMetadata,
      courseProgram: authUser.courseMetadata,
      preferredCurrency: currency,
      isOnboardingComplete: hasInitialAcademic,
    );

    return repo.upsertMyProfile(initial);
  }

  Future<StudentProfile> saveProfile(StudentProfile updated) async {
    final ProfileRepository repo = ref.read(profileRepositoryProvider);
    state = const AsyncLoading<StudentProfile?>();
    try {
      final StudentProfile saved = await repo.upsertMyProfile(updated);
      state = AsyncData<StudentProfile?>(saved);
      await ref
          .read(userPreferencesProvider.notifier)
          .updateCurrency(saved.preferredCurrency);
      return saved;
    } catch (error, stackTrace) {
      state = AsyncError<StudentProfile?>(error, stackTrace);
      rethrow;
    }
  }

  Future<StudentProfile> uploadAvatarAndSave({
    required Uint8List bytes,
    required String fileExtension,
    required String mimeType,
  }) async {
    final AuthSessionUser? user = ref.read(currentAuthUserProvider);
    final StudentProfile? current = state.value;
    if (user == null || current == null) {
      throw StateError('You must be signed in to upload a profile photo.');
    }

    final ProfileRepository repo = ref.read(profileRepositoryProvider);
    final String avatarUrl = await repo.uploadProfileAvatar(
      userId: user.id,
      bytes: bytes,
      fileExtension: fileExtension,
      mimeType: mimeType,
    );

    return saveProfile(current.copyWith(avatarUrl: avatarUrl));
  }
}

final AsyncNotifierProvider<CurrentStudentProfileNotifier, StudentProfile?>
currentStudentProfileProvider =
    AsyncNotifierProvider<CurrentStudentProfileNotifier, StudentProfile?>(
      CurrentStudentProfileNotifier.new,
    );

/// Searches the `public.universities` directory for autocomplete suggestions.
final universitiesSearchProvider = FutureProvider.autoDispose
    .family<List<UniversityEntity>, String>((Ref ref, String query) async {
      return ref
          .watch(profileRepositoryProvider)
          .searchUniversities(query: query);
    });
