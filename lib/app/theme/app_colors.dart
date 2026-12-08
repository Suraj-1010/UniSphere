import 'package:flutter/material.dart';

/// Brand palette for UniSphere: deep blue, royal indigo, and vibrant violet
/// paired with accessible neutral surfaces for Light and Dark modes.
abstract final class AppColors {
  // Brand Core
  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color primaryIndigo = Color(0xFF4F46E5);
  static const Color accentPurple = Color(0xFF7C3AED);

  // Dark Mode Brand Adjustments (higher luminance for WCAG AA contrast)
  static const Color primaryIndigoDark = Color(0xFF818CF8);
  static const Color primaryBlueDark = Color(0xFF60A5FA);
  static const Color accentPurpleDark = Color(0xFFA78BFA);

  // Light Mode Neutrals
  static const Color lightBackground = Color(0xFFF6F8FC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceVariant = Color(0xFFEEF2F9);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF475569);

  // Dark Mode Neutrals
  static const Color darkBackground = Color(0xFF0B1120);
  static const Color darkSurface = Color(0xFF131C31);
  static const Color darkSurfaceVariant = Color(0xFF1B2742);
  static const Color darkBorder = Color(0xFF24324F);
  static const Color darkTextPrimary = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFF94A3B8);

  // Semantic Accents
  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);
  static const Color info = Color(0xFF0EA5E9);

  // Brand Gradients
  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[
      primaryBlue,
      primaryIndigo,
      accentPurple,
    ],
  );
}
