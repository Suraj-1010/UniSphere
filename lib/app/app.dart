import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/app/frame/app_frame.dart';
import 'package:unisphere/app/router.dart';
import 'package:unisphere/app/theme/app_theme.dart';
import 'package:unisphere/app/theme/theme_controller.dart';
import 'package:unisphere/core/constants/app_constants.dart';

/// Root Material 3 widget binding GoRouter navigation, reactive theming,
/// and viewport-responsive typography & icon scaling.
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
      builder: (BuildContext context, Widget? child) {
        final MediaQueryData mediaQuery = MediaQuery.of(context);
        final double windowWidth = MediaQuery.sizeOf(context).width;
        final double viewportWidth =
            windowWidth - AppFrame.navigationWidthFor(windowWidth);
        final ThemeData adaptedTheme = AppTheme.adaptForWidth(
          Theme.of(context),
          viewportWidth,
        );
        final double maxScaleFactor = viewportWidth < 380
            ? 1.15
            : (viewportWidth < 600 ? 1.25 : 1.4);
        final TextScaler clampedTextScaler = mediaQuery.textScaler.clamp(
          minScaleFactor: 0.85,
          maxScaleFactor: maxScaleFactor,
        );

        return MediaQuery(
          data: mediaQuery.copyWith(textScaler: clampedTextScaler),
          child: Theme(
            data: adaptedTheme,
            child: AppFrame(
              router: router,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        );
      },
    );
  }
}
