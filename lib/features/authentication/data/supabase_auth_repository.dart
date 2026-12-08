import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:unisphere/core/constants/app_constants.dart';
import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/features/authentication/domain/auth_repository.dart';
import 'package:unisphere/features/authentication/domain/entities/auth_user_entity.dart';

/// Production [AuthRepository] backed by Supabase Auth (PKCE flow, OAuth,
/// email verification, password recovery, and self-service account deletion).
class SupabaseAuthRepository implements AuthRepository {
  const SupabaseAuthRepository(this._client);

  final SupabaseClient _client;

  String? get _mobileRedirectUri =>
      kIsWeb ? null : AppConstants.supabaseRedirectUri;

  @override
  bool get isBackendConfigured => true;

  @override
  AuthSessionUser? get currentUser {
    final User? user = _client.auth.currentUser;
    return user != null ? _mapUser(user) : null;
  }

  @override
  Stream<({AuthFlowEvent event, AuthSessionUser? user})> watchAuthState() {
    return _client.auth.onAuthStateChange.map((AuthState data) {
      final User? rawUser = data.session?.user;
      return (
        event: _mapEvent(data.event),
        user: rawUser != null ? _mapUser(rawUser) : null,
      );
    });
  }

  @override
  Future<AuthSignUpResult> registerWithEmail({
    required String email,
    required String password,
    required String fullName,
    String? universityName,
    String? department,
    String? courseProgram,
  }) async {
    try {
      final AuthResponse response = await _client.auth.signUp(
        email: email.trim(),
        password: password,
        emailRedirectTo: _mobileRedirectUri,
        data: <String, dynamic>{
          'full_name': fullName.trim(),
          if (universityName != null && universityName.trim().isNotEmpty)
            'university_name': universityName.trim(),
          if (department != null && department.trim().isNotEmpty)
            'department': department.trim(),
          if (courseProgram != null && courseProgram.trim().isNotEmpty)
            'course_program': courseProgram.trim(),
        },
      );

      final User? createdUser = response.user;
      final bool hasActiveSession = response.session != null;

      return AuthSignUpResult(
        user: createdUser != null ? _mapUser(createdUser) : null,
        requiresEmailConfirmation: !hasActiveSession,
      );
    } on AuthException catch (e) {
      throw _mapAuthException(e);
    } catch (e) {
      throw AppException(
        message: 'Unable to complete registration right now. Please try again.',
        cause: e,
      );
    }
  }

  @override
  Future<AuthSessionUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final AuthResponse response = await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final User? user = response.user;
      if (user == null) {
        throw const AppException(
          code: 'empty_user',
          message: 'Sign-in succeeded, but no user profile was returned.',
        );
      }
      return _mapUser(user);
    } on AuthException catch (e) {
      throw _mapAuthException(e);
    } on AppException {
      rethrow;
    } catch (e) {
      throw AppException(
        message: 'Unable to sign in. Check your connection and try again.',
        cause: e,
      );
    }
  }

  @override
  Future<void> signInWithGoogle() async {
    try {
      await _client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: _mobileRedirectUri,
      );
    } on AuthException catch (e) {
      throw _mapAuthException(e);
    } catch (e) {
      throw AppException(
        message: 'Unable to launch Google Sign-In.',
        cause: e,
      );
    }
  }

  @override
  Future<void> signInWithApple() async {
    try {
      await _client.auth.signInWithOAuth(
        OAuthProvider.apple,
        redirectTo: _mobileRedirectUri,
      );
    } on AuthException catch (e) {
      throw _mapAuthException(e);
    } catch (e) {
      throw AppException(
        message: 'Unable to launch Apple Sign-In.',
        cause: e,
      );
    }
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    try {
      await _client.auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: _mobileRedirectUri,
      );
    } on AuthException catch (e) {
      throw _mapAuthException(e);
    } catch (e) {
      throw AppException(
        message: 'Could not send password recovery email.',
        cause: e,
      );
    }
  }

  @override
  Future<void> updatePassword({required String newPassword}) async {
    try {
      await _client.auth.updateUser(UserAttributes(password: newPassword));
    } on AuthException catch (e) {
      throw _mapAuthException(e);
    } catch (e) {
      throw AppException(
        message: 'Could not update your password.',
        cause: e,
      );
    }
  }

  @override
  Future<void> resendVerificationEmail({required String email}) async {
    try {
      await _client.auth.resend(
        type: OtpType.signup,
        email: email.trim(),
        emailRedirectTo: _mobileRedirectUri,
      );
    } on AuthException catch (e) {
      throw _mapAuthException(e);
    } catch (e) {
      throw AppException(
        message: 'Could not resend verification email.',
        cause: e,
      );
    }
  }

  @override
  Future<AuthSessionUser?> refreshCurrentUser() async {
    try {
      final UserResponse response = await _client.auth.getUser();
      final User? user = response.user;
      return user != null ? _mapUser(user) : null;
    } on AuthException catch (e) {
      throw _mapAuthException(e);
    } catch (e) {
      throw AppException(
        message: 'Could not refresh session status.',
        cause: e,
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } on AuthException catch (e) {
      throw _mapAuthException(e);
    } catch (e) {
      throw AppException(
        message: 'Could not complete sign-out.',
        cause: e,
      );
    }
  }

  @override
  Future<void> deleteOwnAccount() async {
    try {
      await _client.rpc<void>('delete_own_account');
      await _client.auth.signOut(scope: SignOutScope.local);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message:
            'Could not delete account (${e.message}). Ensure Phase 2 SQL migration is applied.',
        cause: e,
      );
    } on AuthException catch (e) {
      throw _mapAuthException(e);
    } catch (e) {
      throw AppException(
        message: 'Account deletion failed. Please try again.',
        cause: e,
      );
    }
  }

  AuthSessionUser _mapUser(User user) {
    final Map<String, dynamic> meta =
        user.userMetadata ?? const <String, dynamic>{};
    return AuthSessionUser(
      id: user.id,
      email: user.email ?? '',
      isEmailVerified: user.emailConfirmedAt != null,
      fullNameMetadata:
          (meta['full_name'] as String?) ?? (meta['name'] as String?),
      avatarUrlMetadata:
          (meta['avatar_url'] as String?) ?? (meta['picture'] as String?),
      universityMetadata: meta['university_name'] as String?,
      departmentMetadata: meta['department'] as String?,
      courseMetadata: meta['course_program'] as String?,
      createdAt: DateTime.tryParse(user.createdAt),
    );
  }

  AuthFlowEvent _mapEvent(AuthChangeEvent event) {
    return switch (event) {
      AuthChangeEvent.initialSession => AuthFlowEvent.initialSession,
      AuthChangeEvent.signedIn => AuthFlowEvent.signedIn,
      AuthChangeEvent.signedOut => AuthFlowEvent.signedOut,
      AuthChangeEvent.passwordRecovery => AuthFlowEvent.passwordRecovery,
      AuthChangeEvent.tokenRefreshed => AuthFlowEvent.tokenRefreshed,
      _ => AuthFlowEvent.userUpdated,
    };
  }

  AppException _mapAuthException(AuthException e) {
    final String lower = e.message.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return AppException(
        code: e.code ?? 'invalid_credentials',
        message: 'Incorrect email or password. Please try again.',
        cause: e,
      );
    }
    if (lower.contains('email not confirmed')) {
      return AppException(
        code: e.code ?? 'email_not_confirmed',
        message:
            'Please verify your email address first using the link sent to your inbox.',
        cause: e,
      );
    }
    if (lower.contains('already registered') ||
        lower.contains('already exists')) {
      return AppException(
        code: e.code ?? 'email_exists',
        message: 'An account with this email already exists. Try signing in.',
        cause: e,
      );
    }
    return AppException(
      code: e.code,
      message: e.message,
      cause: e,
    );
  }
}

/// Explicit integration boundary used when `SUPABASE_URL` and
/// `SUPABASE_ANON_KEY` have not yet been supplied via `--dart-define`.
/// Never fabricates fake logins or dummy student sessions.
class UnconfiguredAuthRepository implements AuthRepository {
  const UnconfiguredAuthRepository();

  static const AppException _unconfiguredError = AppException(
    code: 'supabase_not_configured',
    message:
        'Supabase credentials are not configured yet. Add SUPABASE_URL and SUPABASE_ANON_KEY in .env.json and run with --dart-define-from-file=.env.json (see docs/SUPABASE_PHASE2_SETUP.md).',
  );

  @override
  bool get isBackendConfigured => false;

  @override
  AuthSessionUser? get currentUser => null;

  @override
  Stream<({AuthFlowEvent event, AuthSessionUser? user})> watchAuthState() =>
      const Stream<({AuthFlowEvent event, AuthSessionUser? user})>.empty();

  @override
  Future<AuthSignUpResult> registerWithEmail({
    required String email,
    required String password,
    required String fullName,
    String? universityName,
    String? department,
    String? courseProgram,
  }) => Future<AuthSignUpResult>.error(_unconfiguredError);

  @override
  Future<AuthSessionUser> signInWithEmail({
    required String email,
    required String password,
  }) => Future<AuthSessionUser>.error(_unconfiguredError);

  @override
  Future<void> signInWithGoogle() => Future<void>.error(_unconfiguredError);

  @override
  Future<void> signInWithApple() => Future<void>.error(_unconfiguredError);

  @override
  Future<void> sendPasswordResetEmail({required String email}) =>
      Future<void>.error(_unconfiguredError);

  @override
  Future<void> updatePassword({required String newPassword}) =>
      Future<void>.error(_unconfiguredError);

  @override
  Future<void> resendVerificationEmail({required String email}) =>
      Future<void>.error(_unconfiguredError);

  @override
  Future<AuthSessionUser?> refreshCurrentUser() async => null;

  @override
  Future<void> signOut() async {}

  @override
  Future<void> deleteOwnAccount() => Future<void>.error(_unconfiguredError);
}
