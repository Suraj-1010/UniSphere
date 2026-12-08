import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:unisphere/core/services/preferences_service.dart';

/// Immutable local student preferences persisted across app launches.
class UserPreferencesState {
  const UserPreferencesState({
    required this.currencyCode,
    required this.dailyStudyGoalMinutes,
  });

  final String currencyCode;
  final int dailyStudyGoalMinutes;

  UserPreferencesState copyWith({
    String? currencyCode,
    int? dailyStudyGoalMinutes,
  }) {
    return UserPreferencesState(
      currencyCode: currencyCode ?? this.currencyCode,
      dailyStudyGoalMinutes:
          dailyStudyGoalMinutes ?? this.dailyStudyGoalMinutes,
    );
  }
}

class UserPreferencesNotifier extends Notifier<UserPreferencesState> {
  @override
  UserPreferencesState build() {
    final PreferencesService prefs = ref.watch(preferencesServiceProvider);
    return UserPreferencesState(
      currencyCode: prefs.loadCurrencyCode(),
      dailyStudyGoalMinutes: prefs.loadDailyStudyGoalMinutes(),
    );
  }

  Future<void> updateCurrency(String currencyCode) async {
    final String normalized = currencyCode.toUpperCase();
    state = state.copyWith(currencyCode: normalized);
    await ref.read(preferencesServiceProvider).saveCurrencyCode(normalized);
  }

  Future<void> updateDailyStudyGoal(int minutes) async {
    if (minutes <= 0) {
      return;
    }
    state = state.copyWith(dailyStudyGoalMinutes: minutes);
    await ref.read(preferencesServiceProvider).saveDailyStudyGoalMinutes(
          minutes,
        );
  }
}

final NotifierProvider<UserPreferencesNotifier, UserPreferencesState>
userPreferencesProvider =
    NotifierProvider<UserPreferencesNotifier, UserPreferencesState>(
      UserPreferencesNotifier.new,
    );
