/// Domain representation of an authenticated student session user, decoupled
/// from SDK-specific `gotrue` types.
enum AuthFlowEvent {
  initialSession,
  signedIn,
  signedOut,
  passwordRecovery,
  tokenRefreshed,
  userUpdated,
}

class AuthSessionUser {
  const AuthSessionUser({
    required this.id,
    required this.email,
    required this.isEmailVerified,
    this.fullNameMetadata,
    this.avatarUrlMetadata,
    this.universityMetadata,
    this.departmentMetadata,
    this.courseMetadata,
    this.createdAt,
  });

  final String id;
  final String email;
  final bool isEmailVerified;
  final String? fullNameMetadata;
  final String? avatarUrlMetadata;
  final String? universityMetadata;
  final String? departmentMetadata;
  final String? courseMetadata;
  final DateTime? createdAt;
}

class AuthSignUpResult {
  const AuthSignUpResult({
    required this.user,
    required this.requiresEmailConfirmation,
  });

  final AuthSessionUser? user;
  final bool requiresEmailConfirmation;
}
