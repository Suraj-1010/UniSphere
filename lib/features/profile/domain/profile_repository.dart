import 'dart:typed_data';

import 'package:unisphere/features/profile/domain/entities/student_profile.dart';
import 'package:unisphere/features/profile/domain/entities/university_entity.dart';

/// Repository contract for student profile CRUD, avatar uploads, and university
/// lookup (`public.profiles`, `public.universities`, and `avatars` bucket).
abstract interface class ProfileRepository {
  Future<StudentProfile?> fetchMyProfile(String userId);

  Future<StudentProfile> upsertMyProfile(StudentProfile profile);

  Future<String> uploadProfileAvatar({
    required String userId,
    required Uint8List bytes,
    required String fileExtension,
    required String mimeType,
  });

  Future<List<UniversityEntity>> searchUniversities({String query = ''});
}
