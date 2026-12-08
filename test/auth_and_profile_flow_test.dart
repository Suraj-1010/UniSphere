import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:unisphere/app/app.dart';
import 'package:unisphere/app/router.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/features/authentication/domain/auth_repository.dart';
import 'package:unisphere/features/authentication/domain/entities/auth_user_entity.dart';
import 'package:unisphere/features/authentication/presentation/providers/auth_providers.dart';
import 'package:unisphere/features/profile/domain/entities/student_profile.dart';
import 'package:unisphere/features/profile/domain/entities/university_entity.dart';
import 'package:unisphere/features/profile/domain/profile_repository.dart';
import 'package:unisphere/features/profile/presentation/providers/profile_providers.dart';

/// Test-only in-memory [AuthRepository] exercising full authentication flows.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({
    this.requiresEmailConfirmationOnSignUp = true,
    AuthSessionUser? initialUser,
  }) : _currentUser = initialUser;

  final bool requiresEmailConfirmationOnSignUp;
  final StreamController<({AuthFlowEvent event, AuthSessionUser? user})>
  _controller =
      StreamController<({AuthFlowEvent event, AuthSessionUser? user})>.broadcast();

  AuthSessionUser? _currentUser;
  int resendCount = 0;
  bool accountDeleted = false;
  String? lastUpdatedPassword;

  @override
  bool get isBackendConfigured => true;

  @override
  AuthSessionUser? get currentUser => _currentUser;

  @override
  Stream<({AuthFlowEvent event, AuthSessionUser? user})> watchAuthState() =>
      _controller.stream;

  void emitRecoveryEvent(AuthSessionUser user) {
    _currentUser = user;
    _controller.add((event: AuthFlowEvent.passwordRecovery, user: user));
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
    final AuthSessionUser created = AuthSessionUser(
      id: 'student-1',
      email: email.trim(),
      isEmailVerified: !requiresEmailConfirmationOnSignUp,
      fullNameMetadata: fullName.trim(),
      universityMetadata: universityName?.trim(),
      departmentMetadata: department?.trim(),
      courseMetadata: courseProgram?.trim(),
    );

    if (!requiresEmailConfirmationOnSignUp) {
      _currentUser = created;
      _controller.add((event: AuthFlowEvent.signedIn, user: created));
    }

    return AuthSignUpResult(
      user: created,
      requiresEmailConfirmation: requiresEmailConfirmationOnSignUp,
    );
  }

  @override
  Future<AuthSessionUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (password != 'ValidPass123') {
      throw const AppException(
        code: 'invalid_credentials',
        message: 'Incorrect email or password. Please try again.',
      );
    }
    final AuthSessionUser signedIn = AuthSessionUser(
      id: 'student-1',
      email: email.trim(),
      isEmailVerified: true,
      fullNameMetadata: 'Maya Lin',
      universityMetadata: 'University of Toronto',
    );
    _currentUser = signedIn;
    _controller.add((event: AuthFlowEvent.signedIn, user: signedIn));
    return signedIn;
  }

  @override
  Future<void> signInWithGoogle() async {}

  @override
  Future<void> signInWithApple() async {}

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {}

  @override
  Future<void> updatePassword({required String newPassword}) async {
    lastUpdatedPassword = newPassword;
  }

  @override
  Future<void> resendVerificationEmail({required String email}) async {
    resendCount += 1;
  }

  @override
  Future<AuthSessionUser?> refreshCurrentUser() async => _currentUser;

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _controller.add((event: AuthFlowEvent.signedOut, user: null));
  }

  @override
  Future<void> deleteOwnAccount() async {
    accountDeleted = true;
    _currentUser = null;
    _controller.add((event: AuthFlowEvent.signedOut, user: null));
  }

  Future<void> dispose() => _controller.close();
}

/// Test-only in-memory [ProfileRepository] storing student profiles & avatars.
class FakeProfileRepository implements ProfileRepository {
  final Map<String, StudentProfile> _profiles = <String, StudentProfile>{};

  void seedProfile(StudentProfile profile) {
    _profiles[profile.id] = profile;
  }

  @override
  Future<StudentProfile?> fetchMyProfile(String userId) async =>
      _profiles[userId];

  @override
  Future<StudentProfile> upsertMyProfile(StudentProfile profile) async {
    _profiles[profile.id] = profile;
    return profile;
  }

  @override
  Future<String> uploadProfileAvatar({
    required String userId,
    required Uint8List bytes,
    required String fileExtension,
    required String mimeType,
  }) async {
    return 'https://cdn.unisphere.test/avatars/$userId/avatar.$fileExtension';
  }

  @override
  Future<List<UniversityEntity>> searchUniversities({String query = ''}) async {
    return const <UniversityEntity>[
      UniversityEntity(
        id: 'uni-1',
        name: 'University of Toronto',
        country: 'Canada',
      ),
    ];
  }
}

Future<Widget> _buildApp({
  required FakeAuthRepository authRepo,
  required FakeProfileRepository profileRepo,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final SharedPreferences prefs = await SharedPreferences.getInstance();

  return ProviderScope(
    overrides: [
      preferencesServiceProvider.overrideWithValue(PreferencesService(prefs)),
      authRepositoryProvider.overrideWithValue(authRepo),
      profileRepositoryProvider.overrideWithValue(profileRepo),
    ],
    child: const UniSphereApp(),
  );
}

void main() {
  testWidgets(
    'Student registration routes to Email Verification and resends confirmation',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1236, 2745);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final FakeAuthRepository authRepo = FakeAuthRepository(
        requiresEmailConfirmationOnSignUp: true,
      );
      final FakeProfileRepository profileRepo = FakeProfileRepository();
      addTearDown(authRepo.dispose);

      await tester.pumpWidget(
        await _buildApp(authRepo: authRepo, profileRepo: profileRepo),
      );
      await tester.pumpAndSettle();

      // Open Sign In from Dashboard header CTA, then go to Create Student Account
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      final Finder createAccountLink = find.widgetWithText(
        TextButton,
        'Create Student Account',
      );
      await tester.ensureVisible(createAccountLink);
      await tester.tap(createAccountLink);
      await tester.pumpAndSettle();

      // Fill out registration fields
      final Finder fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Maya Lin');
      await tester.enterText(fields.at(1), 'maya@utoronto.ca');
      await tester.enterText(fields.at(2), 'University of Toronto');
      await tester.enterText(fields.at(3), 'School of Computing');
      await tester.enterText(fields.at(4), 'B.Sc. Computer Science');

      // Scroll the registration ListView down to password fields & submit CTA
      await tester.drag(find.byType(ListView).first, const Offset(0, -450));
      await tester.pumpAndSettle();

      await tester.enterText(fields.at(5), 'ValidPass123');
      await tester.enterText(fields.at(6), 'ValidPass123');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      final Finder submitButton = find.widgetWithText(
        UniSphereButton,
        'Create Student Account',
      );
      await tester.tap(submitButton);
      await tester.pumpAndSettle();

      // Verify transition to EmailVerificationScreen
      expect(find.text('Verify your student email'), findsOneWidget);
      expect(find.textContaining('maya@utoronto.ca'), findsOneWidget);

      await tester.tap(find.text('Resend Verification Email'));
      await tester.pumpAndSettle();
      expect(authRepo.resendCount, equals(1));
      expect(
        find.textContaining('Verification email resent'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Login updates Dashboard dynamically, supports Profile Edit, and Signs Out',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1236, 2745);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final FakeAuthRepository authRepo = FakeAuthRepository();
      final FakeProfileRepository profileRepo = FakeProfileRepository()
        ..seedProfile(
          const StudentProfile(
            id: 'student-1',
            email: 'maya@utoronto.ca',
            fullName: 'Maya Lin',
            universityName: 'University of Toronto',
            department: 'Computing',
            courseProgram: 'Computer Science',
            isOnboardingComplete: true,
          ),
        );
      addTearDown(authRepo.dispose);

      await tester.pumpWidget(
        await _buildApp(authRepo: authRepo, profileRepo: profileRepo),
      );
      await tester.pumpAndSettle();

      // Open Sign In and authenticate
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      final Finder loginFields = find.byType(TextFormField);
      await tester.enterText(loginFields.at(0), 'maya@utoronto.ca');
      await tester.enterText(loginFields.at(1), 'ValidPass123');
      await tester.tap(find.widgetWithText(UniSphereButton, 'Sign In'));
      await tester.pumpAndSettle();

      // Verify Dashboard reflects signed-in student's real profile data
      expect(find.textContaining('Maya Lin!'), findsOneWidget);
      expect(find.text('University of Toronto'), findsOneWidget);

      // Navigate to Profile tab -> Edit Profile -> update Course
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Maya Lin'), findsOneWidget);

      await tester.tap(find.widgetWithText(UniSphereButton, 'Edit Profile'));
      await tester.pumpAndSettle();

      final Finder editFields = find.byType(TextFormField);
      await tester.enterText(editFields.at(3), 'Data Science & AI');

      await tester.drag(find.byType(ListView).first, const Offset(0, -520));
      await tester.pumpAndSettle();

      final Finder saveButton = find.widgetWithText(
        UniSphereButton,
        'Save Changes',
      );
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(find.textContaining('Data Science & AI'), findsOneWidget);

      // Open Account Settings via AppBar icon button and Sign Out securely
      await tester.tap(find.byTooltip('Account & Security'));
      await tester.pumpAndSettle();

      await tester.drag(find.byType(ListView).first, const Offset(0, -360));
      await tester.pumpAndSettle();

      final Finder signOutBtn = find.widgetWithText(
        UniSphereButton,
        'Sign Out Securely',
      );
      await tester.tap(signOutBtn);
      await tester.pumpAndSettle();

      // Confirm modal dialog
      await tester.tap(find.widgetWithText(UniSphereButton, 'Sign Out'));
      await tester.pumpAndSettle();

      expect(authRepo.currentUser, isNull);
    },
  );

  testWidgets(
    'Protected profile routes redirect when signed out & recovery opens UpdatePassword',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final FakeAuthRepository authRepo = FakeAuthRepository();
      final FakeProfileRepository profileRepo = FakeProfileRepository();
      addTearDown(authRepo.dispose);

      final ProviderContainer container = ProviderContainer(
        overrides: [
          preferencesServiceProvider.overrideWithValue(
            PreferencesService(prefs),
          ),
          authRepositoryProvider.overrideWithValue(authRepo),
          profileRepositoryProvider.overrideWithValue(profileRepo),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const UniSphereApp(),
        ),
      );
      await tester.pumpAndSettle();

      final GoRouter router = container.read(appRouterProvider);

      // Navigating to protected /profile/edit while signed out redirects to /auth
      router.go(AppRoutes.profileEdit);
      await tester.pumpAndSettle();
      expect(find.text('Sign In'), findsWidgets);

      // Emitting passwordRecovery redirects automatically to /auth/update-password
      authRepo.emitRecoveryEvent(
        const AuthSessionUser(
          id: 'student-1',
          email: 'maya@utoronto.ca',
          isEmailVerified: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Choose a strong password'), findsOneWidget);

      // Test avatar upload via CurrentStudentProfileNotifier
      profileRepo.seedProfile(
        const StudentProfile(
          id: 'student-1',
          email: 'maya@utoronto.ca',
          fullName: 'Maya Lin',
          isOnboardingComplete: true,
        ),
      );
      await container.read(currentStudentProfileProvider.future);
      final StudentProfile withAvatar = await container
          .read(currentStudentProfileProvider.notifier)
          .uploadAvatarAndSave(
            bytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
            fileExtension: 'png',
            mimeType: 'image/png',
          );
      expect(
        withAvatar.avatarUrl,
        equals('https://cdn.unisphere.test/avatars/student-1/avatar.png'),
      );
    },
  );
}
