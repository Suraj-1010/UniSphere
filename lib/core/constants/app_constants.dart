/// Application-wide constants for UniSphere.
abstract final class AppConstants {
  static const String appName = 'UniSphere';
  static const String appTagline =
      'Everything a student needs, in one place.';
  static const String appVersion = '1.0.0';

  /// Deep-link callback URI registered in AndroidManifest.xml and Info.plist.
  static const String supabaseRedirectUri =
      'io.supabase.unisphere://login-callback';

  /// Maximum profile photo upload size (5 MB), matching Storage bucket policy.
  static const int maxAvatarBytes = 5 * 1024 * 1024;

  /// Default daily study target in minutes (2 hours).
  static const int defaultDailyStudyGoalMinutes = 120;

  /// Supported study goal presets in minutes.
  static const List<int> studyGoalPresetsMinutes = <int>[45, 90, 120, 180, 240];

  /// Default ISO 4217 currency code for Student Wallet.
  static const String defaultCurrencyCode = 'USD';

  /// SharedPreferences storage keys.
  static const String prefThemeModeKey = 'unisphere.theme_mode';
  static const String prefCurrencyCodeKey = 'unisphere.currency_code';
  static const String prefDailyStudyGoalKey = 'unisphere.daily_study_goal_min';
}
