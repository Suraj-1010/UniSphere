import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:unisphere/app/theme/theme_controller.dart';
import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/utils/currency_formatter.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/utils/validators.dart';
import 'package:unisphere/features/authentication/domain/entities/auth_user_entity.dart';
import 'package:unisphere/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:unisphere/features/dashboard/domain/entities/dashboard_overview.dart';
import 'package:unisphere/features/profile/domain/entities/student_profile.dart';
import 'package:unisphere/features/profile/presentation/providers/user_preferences_provider.dart';

void main() {
  group('CurrencyFormatter & DateTimeFormatter', () {
    test('formats decimal and zero-decimal currencies accurately', () {
      expect(
        CurrencyFormatter.format(42.5, currencyCode: 'USD'),
        equals(r'$42.50'),
      );
      expect(
        CurrencyFormatter.format(1200, currencyCode: 'JPY'),
        equals('¥1,200'),
      );
      expect(
        CurrencyFormatter.format(19.99, currencyCode: 'EUR'),
        equals('€19.99'),
      );
    });

    test('computes greetings and duration strings properly', () {
      expect(DateTimeFormatter.greetingForHour(8), equals('Good morning'));
      expect(DateTimeFormatter.greetingForHour(14), equals('Good afternoon'));
      expect(DateTimeFormatter.greetingForHour(20), equals('Good evening'));

      expect(DateTimeFormatter.formatMinutesDuration(45), equals('45m'));
      expect(DateTimeFormatter.formatMinutesDuration(120), equals('2h'));
      expect(DateTimeFormatter.formatMinutesDuration(150), equals('2h 30m'));
    });
  });

  group('Validators & StudentProfile domain helpers', () {
    test('validates emails, strong passwords, and confirmations', () {
      expect(Validators.email(''), isNotNull);
      expect(Validators.email('not-an-email'), isNotNull);
      expect(Validators.email('student@mit.edu'), isNull);

      expect(Validators.strongPassword('short1'), isNotNull);
      expect(Validators.strongPassword('onlyletters'), isNotNull);
      expect(Validators.strongPassword('SecurePass9'), isNull);

      expect(Validators.confirmPassword('SecurePass8', 'SecurePass9'), isNotNull);
      expect(Validators.confirmPassword('SecurePass9', 'SecurePass9'), isNull);
    });

    test('computes initials and academic summary accurately', () {
      const StudentProfile profile = StudentProfile(
        id: 'u-1',
        email: 'maya@utoronto.ca',
        fullName: 'Maya Lin',
        universityName: 'University of Toronto',
        department: 'Computer Science',
        courseProgram: 'B.Sc. Software Engineering',
        academicYear: 3,
      );

      expect(profile.initials, equals('ML'));
      expect(
        profile.academicSummary,
        equals('B.Sc. Software Engineering • Computer Science • Year 3'),
      );
    });
  });

  group('PreferencesService & Riverpod Controllers', () {
    test('persists theme mode, currency, and study target', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final PreferencesService service = PreferencesService(prefs);

      final ProviderContainer container = ProviderContainer(
        overrides: [
          preferencesServiceProvider.overrideWithValue(service),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(themeModeProvider), equals(ThemeMode.system));
      await container
          .read(themeModeProvider.notifier)
          .setThemeMode(ThemeMode.dark);
      expect(container.read(themeModeProvider), equals(ThemeMode.dark));
      expect(service.loadThemeMode(), equals(ThemeMode.dark));

      await container
          .read(userPreferencesProvider.notifier)
          .updateCurrency('eur');
      await container
          .read(userPreferencesProvider.notifier)
          .updateDailyStudyGoal(180);

      final UserPreferencesState updated = container.read(
        userPreferencesProvider,
      );
      expect(updated.currencyCode, equals('EUR'));
      expect(updated.dailyStudyGoalMinutes, equals(180));
      expect(service.loadCurrencyCode(), equals('EUR'));
      expect(service.loadDailyStudyGoalMinutes(), equals(180));
    });
  });

  group('DashboardRepositoryImpl', () {
    test('reflects unauthenticated vs authenticated student profile data', () async {
      const DashboardRepositoryImpl unconfiguredRepo = DashboardRepositoryImpl(
        isBackendConfigured: false,
      );
      final DashboardOverview overview =
          await unconfiguredRepo.fetchDashboardOverview();

      expect(overview.isAuthenticated, isFalse);
      expect(overview.isBackendConnected, isFalse);
      expect(overview.studentDisplayName, isNull);
      expect(overview.todaysClasses, isEmpty);

      const AuthSessionUser sessionUser = AuthSessionUser(
        id: 'user-123',
        email: 'maya@utoronto.ca',
        isEmailVerified: true,
      );
      const StudentProfile profile = StudentProfile(
        id: 'user-123',
        email: 'maya@utoronto.ca',
        fullName: 'Maya Lin',
        universityName: 'University of Toronto',
        department: 'Engineering',
        courseProgram: 'Computer Engineering',
        isOnboardingComplete: true,
      );

      const DashboardRepositoryImpl authenticatedRepo = DashboardRepositoryImpl(
        isBackendConfigured: true,
        authUser: sessionUser,
        studentProfile: profile,
      );
      final DashboardOverview signedInOverview =
          await authenticatedRepo.fetchDashboardOverview();

      expect(signedInOverview.isAuthenticated, isTrue);
      expect(signedInOverview.isBackendConnected, isTrue);
      expect(signedInOverview.studentDisplayName, equals('Maya Lin'));
      expect(
        signedInOverview.universityName,
        equals('University of Toronto'),
      );
      expect(
        signedInOverview.departmentAndCourse,
        equals('Computer Engineering • Engineering'),
      );
    });
  });
}
