import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/app/router.dart';
import 'package:unisphere/app/theme/app_theme.dart';
import 'package:unisphere/app/theme/theme_controller.dart';
import 'package:unisphere/core/constants/app_constants.dart';

/// Root Material 3 widget binding GoRouter navigation and reactive theming.
class UniSphereApp extends ConsumerWidget {
  const UniSphereApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final GoRouter router = ref.watch(appRouterProvider);
    final ThemeMode themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
