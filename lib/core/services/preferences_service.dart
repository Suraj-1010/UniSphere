import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:unisphere/core/constants/app_constants.dart';

/// Thin wrapper around [SharedPreferences] for typed local preferences.
class PreferencesService {
  const PreferencesService(this._prefs);

  final SharedPreferences _prefs;

  SharedPreferences get sharedPreferences => _prefs;

  ThemeMode loadThemeMode() {
    final String? raw = _prefs.getString(AppConstants.prefThemeModeKey);
    return switch (raw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> saveThemeMode(ThemeMode mode) async {
    final String value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await _prefs.setString(AppConstants.prefThemeModeKey, value);
  }

  String loadCurrencyCode() {
    return _prefs.getString(AppConstants.prefCurrencyCodeKey) ??
        AppConstants.defaultCurrencyCode;
  }

  Future<void> saveCurrencyCode(String currencyCode) async {
    await _prefs.setString(
      AppConstants.prefCurrencyCodeKey,
      currencyCode.toUpperCase(),
    );
  }

  int loadDailyStudyGoalMinutes() {
    return _prefs.getInt(AppConstants.prefDailyStudyGoalKey) ??
        AppConstants.defaultDailyStudyGoalMinutes;
  }

  Future<void> saveDailyStudyGoalMinutes(int minutes) async {
    await _prefs.setInt(AppConstants.prefDailyStudyGoalKey, minutes);
  }
}

/// Overridden in `main.dart` once `SharedPreferences.getInstance()` resolves.
final Provider<PreferencesService> preferencesServiceProvider =
    Provider<PreferencesService>((Ref ref) {
  throw UnimplementedError(
    'preferencesServiceProvider must be overridden in ProviderScope.',
  );
});
