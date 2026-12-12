import 'package:unisphere/shared/models/social_models.dart';

/// Private campus member profile entity mapped 1:1 with `public.profiles`.
class StudentProfile {
  const StudentProfile({
    required this.id,
    required this.email,
    required this.fullName,
    this.role = CampusRole.student,
    this.studentIdNumber,
    this.avatarUrl,
    this.bio,
    this.universityId,
    this.universityName,
    this.department,
    this.courseProgram,
    this.academicYear,
    this.preferredCurrency = 'USD',
    this.isOnboardingComplete = false,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String email;
  final String fullName;
  final CampusRole role;
  final String? studentIdNumber;
  final String? avatarUrl;
  final String? bio;
  final String? universityId;
  final String? universityName;
  final String? department;
  final String? courseProgram;
  final int? academicYear;
  final String preferredCurrency;
  final bool isOnboardingComplete;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  String get initials {
    final List<String> parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((String s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return email.isNotEmpty ? email[0].toUpperCase() : 'S';
    }
    if (parts.length == 1) {
      return parts.first[0].toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  String? get academicSummary {
    final List<String> segments = <String>[
      if (courseProgram != null && courseProgram!.trim().isNotEmpty)
        courseProgram!.trim(),
      if (department != null && department!.trim().isNotEmpty)
        department!.trim(),
      if (academicYear != null) 'Year $academicYear',
    ];
    return segments.isEmpty ? null : segments.join(' • ');
  }

  StudentProfile copyWith({
    String? email,
    String? fullName,
    CampusRole? role,
    String? studentIdNumber,
    bool clearStudentIdNumber = false,
    String? avatarUrl,
    bool clearAvatarUrl = false,
    String? bio,
    String? universityId,
    bool clearUniversityId = false,
    String? universityName,
    String? department,
    String? courseProgram,
    int? academicYear,
    bool clearAcademicYear = false,
    String? preferredCurrency,
    bool? isOnboardingComplete,
  }) {
    return StudentProfile(
      id: id,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      role: role ?? this.role,
      studentIdNumber: clearStudentIdNumber
          ? null
          : (studentIdNumber ?? this.studentIdNumber),
      avatarUrl: clearAvatarUrl ? null : (avatarUrl ?? this.avatarUrl),
      bio: bio ?? this.bio,
      universityId:
          clearUniversityId ? null : (universityId ?? this.universityId),
      universityName: universityName ?? this.universityName,
      department: department ?? this.department,
      courseProgram: courseProgram ?? this.courseProgram,
      academicYear:
          clearAcademicYear ? null : (academicYear ?? this.academicYear),
      preferredCurrency: preferredCurrency ?? this.preferredCurrency,
      isOnboardingComplete: isOnboardingComplete ?? this.isOnboardingComplete,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
