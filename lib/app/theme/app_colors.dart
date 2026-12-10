import 'package:flutter/material.dart';

/// Brand palette for UniSphere: crisp blue and royal indigo accents paired
/// with accessible light surfaces and true neutral obsidian/charcoal dark tones.
abstract final class AppColors {
  // Brand Core (Light Mode)
  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color primaryIndigo = Color(0xFF4F46E5);
  static const Color accentPurple = Color(0xFF7C3AED);

  // Dark Mode Brand Adjustments (clean sky/slate accents without purple cast)
  static const Color primaryIndigoDark = Color(0xFF5B8DEF);
  static const Color primaryBlueDark = Color(0xFF60A5FA);
  static const Color accentPurpleDark = Color(0xFF7AA2F7);

  // Light Mode Neutrals
  static const Color lightBackground = Color(0xFFF6F8FC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceVariant = Color(0xFFEEF2F9);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF475569);

  // True Neutral Dark Mode Surfaces (obsidian & charcoal, zero purple cast)
  static const Color darkBackground = Color(0xFF0A0A0C);
  static const Color darkSurface = Color(0xFF131417);
  static const Color darkSurfaceVariant = Color(0xFF1C1E24);
  static const Color darkBorder = Color(0xFF282B33);
  static const Color darkTextPrimary = Color(0xFFF4F5F7);
  static const Color darkTextSecondary = Color(0xFFA0A6B2);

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

  static const LinearGradient darkHeroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[
      Color(0xFF14161B),
      Color(0xFF1B1F27),
      Color(0xFF121419),
    ],
  );
}
