import 'package:flutter/material.dart';

/// Material 3 typography scale tuned for legibility, clear visual hierarchy,
/// and smooth proportional scaling on compact viewports.
abstract final class AppTypography {
  static const String displayFamily = 'Bricolage Grotesque';
  static const String textFamily = 'Figtree';

  /// Returns the responsive font scale factor for a given viewport [width].
  static double responsiveScaleForWidth(double width) {
    if (width < 360) {
      return 0.86;
    }
    if (width < 420) {
      return 0.92;
    }
    if (width < 600) {
      return 0.96;
    }
    return 1.0;
  }

  /// Returns the harmonious default icon size for a given viewport [width].
  static double responsiveIconSizeForWidth(double width) {
    if (width < 340) {
      return 19;
    }
    if (width < 380) {
      return 20;
    }
    if (width < 600) {
      return 22;
    }
    return 24;
  }

  static TextTheme buildTextTheme(
    Color primary,
    Color secondary, {
    double scale = 1.0,
  }) {
    return TextTheme(
      displaySmall: TextStyle(
        fontFamily: displayFamily,
        fontSize: 32 * scale,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
        height: 1.2,
        color: primary,
      ),
      headlineMedium: TextStyle(
        fontFamily: displayFamily,
        fontSize: 26 * scale,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        height: 1.25,
        color: primary,
      ),
      headlineSmall: TextStyle(
        fontFamily: displayFamily,
        fontSize: 22 * scale,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        height: 1.3,
        color: primary,
      ),
      titleLarge: TextStyle(
        fontFamily: displayFamily,
        fontSize: 18 * scale,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        height: 1.35,
        color: primary,
      ),
      titleMedium: TextStyle(
        fontFamily: textFamily,
        fontSize: 16 * scale,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        height: 1.4,
        color: primary,
      ),
      titleSmall: TextStyle(
        fontFamily: textFamily,
        fontSize: 14 * scale,
        fontWeight: FontWeight.w600,
        height: 1.4,
        color: primary,
      ),
      bodyLarge: TextStyle(
        fontFamily: textFamily,
        fontSize: 16 * scale,
        fontWeight: FontWeight.w400,
        height: 1.5,
        color: primary,
      ),
      bodyMedium: TextStyle(
        fontFamily: textFamily,
        fontSize: 14 * scale,
        fontWeight: FontWeight.w400,
        height: 1.5,
        color: secondary,
      ),
      bodySmall: TextStyle(
        fontFamily: textFamily,
        fontSize: 12 * scale,
        fontWeight: FontWeight.w500,
        height: 1.4,
        color: secondary,
      ),
      labelLarge: TextStyle(
        fontFamily: textFamily,
        fontSize: 14 * scale,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        color: primary,
      ),
      labelMedium: TextStyle(
        fontFamily: textFamily,
        fontSize: 12 * scale,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: secondary,
      ),
      labelSmall: TextStyle(
        fontFamily: textFamily,
        fontSize: 11 * scale,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.2,
        color: secondary,
      ),
    );
  }

  /// Proportionally scales every defined font size in [base] by [scale].
  static TextTheme scaleTextTheme(TextTheme base, double scale) {
    if (scale == 1.0) {
      return base;
    }
    return base.copyWith(
      displayLarge: _scaleStyle(base.displayLarge, scale),
      displayMedium: _scaleStyle(base.displayMedium, scale),
      displaySmall: _scaleStyle(base.displaySmall, scale),
      headlineLarge: _scaleStyle(base.headlineLarge, scale),
      headlineMedium: _scaleStyle(base.headlineMedium, scale),
      headlineSmall: _scaleStyle(base.headlineSmall, scale),
      titleLarge: _scaleStyle(base.titleLarge, scale),
      titleMedium: _scaleStyle(base.titleMedium, scale),
      titleSmall: _scaleStyle(base.titleSmall, scale),
      bodyLarge: _scaleStyle(base.bodyLarge, scale),
      bodyMedium: _scaleStyle(base.bodyMedium, scale),
      bodySmall: _scaleStyle(base.bodySmall, scale),
      labelLarge: _scaleStyle(base.labelLarge, scale),
      labelMedium: _scaleStyle(base.labelMedium, scale),
      labelSmall: _scaleStyle(base.labelSmall, scale),
    );
  }

  static TextStyle? _scaleStyle(TextStyle? style, double scale) {
    if (style == null) {
      return null;
    }
    final double? fontSize = style.fontSize;
    if (fontSize == null) {
      return style;
    }
    return style.copyWith(fontSize: fontSize * scale);
  }
}
