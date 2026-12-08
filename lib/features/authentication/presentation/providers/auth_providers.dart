import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:unisphere/core/services/supabase_service.dart';
import 'package:unisphere/features/authentication/data/supabase_auth_repository.dart';
import 'package:unisphere/features/authentication/domain/auth_repository.dart';
import 'package:unisphere/features/authentication/domain/entities/auth_user_entity.dart';

/// Provides [SupabaseAuthRepository] when Supabase is configured, or
/// [UnconfiguredAuthRepository] otherwise.
final Provider<AuthRepository> authRepositoryProvider =
    Provider<AuthRepository>((Ref ref) {
  final SupabaseClient? client = ref.watch(supabaseClientProvider);
  if (client == null) {
    return const UnconfiguredAuthRepository();
  }
  return SupabaseAuthRepository(client);
});

/// Emits live authentication state transitions (`signedIn`, `signedOut`,
/// `passwordRecovery`, etc.).
final StreamProvider<({AuthFlowEvent event, AuthSessionUser? user})>
authStateChangesProvider =
    StreamProvider<({AuthFlowEvent event, AuthSessionUser? user})>((Ref ref) {
  return ref.watch(authRepositoryProvider).watchAuthState();
});

/// Reactive current authenticated user (`null` when signed out).
final Provider<AuthSessionUser?> currentAuthUserProvider =
    Provider<AuthSessionUser?>((Ref ref) {
  final AsyncValue<({AuthFlowEvent event, AuthSessionUser? user})> streamState =
      ref.watch(authStateChangesProvider);
  return streamState.when(
    data: (({AuthFlowEvent event, AuthSessionUser? user}) payload) =>
        payload.user,
    loading: () => ref.watch(authRepositoryProvider).currentUser,
    error: (_, _) => ref.watch(authRepositoryProvider).currentUser,
  );
});

/// Tracks whether the user entered via a password-recovery deep link.
final Provider<bool> isPasswordRecoveryEventProvider = Provider<bool>((
  Ref ref,
) {
  final AsyncValue<({AuthFlowEvent event, AuthSessionUser? user})> streamState =
      ref.watch(authStateChangesProvider);
  return streamState.maybeWhen(
    data: (({AuthFlowEvent event, AuthSessionUser? user}) payload) =>
        payload.event == AuthFlowEvent.passwordRecovery,
    orElse: () => false,
  );
});

/// Action controller for login, registration, OAuth, password recovery,
/// verification resend, logout, and self-service account deletion.
class AuthController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  Future<AuthSignUpResult> register({
    required String email,
    required String password,
    required String fullName,
    String? universityName,
    String? department,
    String? courseProgram,
  }) async {
    state = const AsyncLoading<void>();
    try {
      final AuthSignUpResult result = await ref
          .read(authRepositoryProvider)
          .registerWithEmail(
            email: email,
            password: password,
            fullName: fullName,
            universityName: universityName,
            department: department,
            courseProgram: courseProgram,
          );
      state = const AsyncData<void>(null);
      return result;
    } catch (error, stackTrace) {
      state = AsyncError<void>(error, stackTrace);
      rethrow;
    }
  }

  Future<AuthSessionUser> signIn({
    required String email,
    required String password,
  }) async {
    state = const AsyncLoading<void>();
    try {
      final AuthSessionUser user = await ref
          .read(authRepositoryProvider)
          .signInWithEmail(email: email, password: password);
      state = const AsyncData<void>(null);
      return user;
    } catch (error, stackTrace) {
      state = AsyncError<void>(error, stackTrace);
      rethrow;
    }
  }

  Future<void> signInWithGoogle() async {
    state = const AsyncLoading<void>();
    state = await AsyncValue.guard(
      () => ref.read(authRepositoryProvider).signInWithGoogle(),
    );
    if (state.hasError) {
      Error.throwWithStackTrace(state.error!, state.stackTrace!);
    }
  }

  Future<void> signInWithApple() async {
    state = const AsyncLoading<void>();
    state = await AsyncValue.guard(
      () => ref.read(authRepositoryProvider).signInWithApple(),
    );
    if (state.hasError) {
      Error.throwWithStackTrace(state.error!, state.stackTrace!);
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    state = const AsyncLoading<void>();
    state = await AsyncValue.guard(
      () =>
          ref.read(authRepositoryProvider).sendPasswordResetEmail(email: email),
    );
    if (state.hasError) {
      Error.throwWithStackTrace(state.error!, state.stackTrace!);
    }
  }

  Future<void> updatePassword(String newPassword) async {
    state = const AsyncLoading<void>();
    state = await AsyncValue.guard(
      () => ref
          .read(authRepositoryProvider)
          .updatePassword(newPassword: newPassword),
    );
    if (state.hasError) {
      Error.throwWithStackTrace(state.error!, state.stackTrace!);
    }
  }

  Future<void> resendVerificationEmail(String email) async {
    state = const AsyncLoading<void>();
    state = await AsyncValue.guard(
      () => ref
          .read(authRepositoryProvider)
          .resendVerificationEmail(email: email),
    );
    if (state.hasError) {
      Error.throwWithStackTrace(state.error!, state.stackTrace!);
    }
  }

  Future<void> signOut() async {
    state = const AsyncLoading<void>();
    state = await AsyncValue.guard(
      () => ref.read(authRepositoryProvider).signOut(),
    );
    if (state.hasError) {
      Error.throwWithStackTrace(state.error!, state.stackTrace!);
    }
  }

  Future<void> deleteOwnAccount() async {
    state = const AsyncLoading<void>();
    state = await AsyncValue.guard(
      () => ref.read(authRepositoryProvider).deleteOwnAccount(),
    );
    if (state.hasError) {
      Error.throwWithStackTrace(state.error!, state.stackTrace!);
    }
  }
}

final AsyncNotifierProvider<AuthController, void> authControllerProvider =
    AsyncNotifierProvider<AuthController, void>(AuthController.new);
