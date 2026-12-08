import 'package:unisphere/features/authentication/domain/entities/auth_user_entity.dart';

/// Repository contract for Module 1: Authentication and Session Management.
abstract interface class AuthRepository {
  bool get isBackendConfigured;

  AuthSessionUser? get currentUser;

  Stream<({AuthFlowEvent event, AuthSessionUser? user})> watchAuthState();

  Future<AuthSignUpResult> registerWithEmail({
    required String email,
    required String password,
    required String fullName,
    String? universityName,
    String? department,
    String? courseProgram,
  });

  Future<AuthSessionUser> signInWithEmail({
    required String email,
    required String password,
  });

  Future<void> signInWithGoogle();

  Future<void> signInWithApple();

  Future<void> sendPasswordResetEmail({required String email});

  Future<void> updatePassword({required String newPassword});

  Future<void> resendVerificationEmail({required String email});

  Future<AuthSessionUser?> refreshCurrentUser();

  Future<void> signOut();

  Future<void> deleteOwnAccount();
}
