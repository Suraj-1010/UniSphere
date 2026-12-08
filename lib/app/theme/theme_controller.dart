import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:unisphere/core/services/preferences_service.dart';

/// Persisted [ThemeMode] state controller supporting System, Light, and Dark.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    return ref.watch(preferencesServiceProvider).loadThemeMode();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (state == mode) {
      return;
    }
    state = mode;
    await ref.read(preferencesServiceProvider).saveThemeMode(mode);
  }

  Future<void> cycleBrightness(Brightness currentPlatformBrightness) async {
    final bool currentlyDark = switch (state) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system => currentPlatformBrightness == Brightness.dark,
    };
    await setThemeMode(currentlyDark ? ThemeMode.light : ThemeMode.dark);
  }
}

final NotifierProvider<ThemeModeNotifier, ThemeMode> themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);
