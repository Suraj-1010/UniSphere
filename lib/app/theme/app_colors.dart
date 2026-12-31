import 'package:flutter/material.dart';

/// UniSphere palette: ultramarine ink on cool paper, with one highlighter-lime
/// marker reserved for "you are here" and "this matters". Dark mode stays a
/// true neutral obsidian.
abstract final class AppColors {
  // Ink (Light Mode)
  static const Color primaryBlue = Color(0xFF2F6BFF);
  static const Color primaryIndigo = Color(0xFF2A3FE5);
  static const Color accentPurple = Color(0xFF7440DB);

  // Ink (Dark Mode)
  static const Color primaryIndigoDark = Color(0xFF7EA2FF);
  static const Color primaryBlueDark = Color(0xFF7CB8FF);
  static const Color accentPurpleDark = Color(0xFFA9BCFF);

  /// The signature highlighter. Always pair with [onMarker].
  static const Color marker = Color(0xFFD7F24A);
  static const Color onMarker = Color(0xFF141A08);

  /// Social warmth: likes, live and "new" states.
  static const Color coral = Color(0xFFF0523D);

  // Light Mode Neutrals
  static const Color lightBackground = Color(0xFFF3F5FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceVariant = Color(0xFFE9EDF6);
  static const Color lightBorder = Color(0xFFDCE2EE);
  static const Color lightTextPrimary = Color(0xFF10141F);
  static const Color lightTextSecondary = Color(0xFF4B5569);

  // True Neutral Dark Mode Surfaces (obsidian & charcoal, zero purple cast)
  static const Color darkBackground = Color(0xFF0A0A0C);
  static const Color darkSurface = Color(0xFF131417);
  static const Color darkSurfaceVariant = Color(0xFF1C1E24);
  static const Color darkBorder = Color(0xFF282B33);
  static const Color darkTextPrimary = Color(0xFFF4F5F7);
  static const Color darkTextSecondary = Color(0xFFA0A6B2);

  // Semantic Accents
  static const Color success = Color(0xFF0E9F6E);
  static const Color warning = Color(0xFFD97706);
  static const Color error = Color(0xFFEF4444);
  static const Color info = Color(0xFF0B8FC4);

  // Brand Gradients
  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[
      Color(0xFF17259B),
      primaryIndigo,
      primaryBlue,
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

  /// Backgrounds for stories and Bites. Every pair keeps white text readable.
  static const List<List<Color>> storyInks = <List<Color>>[
    <Color>[Color(0xFF17259B), Color(0xFF2F6BFF)],
    <Color>[Color(0xFF0B4F4A), Color(0xFF0E9F6E)],
    <Color>[Color(0xFF7A1F2B), Color(0xFFD9452F)],
    <Color>[Color(0xFF3B1C7A), Color(0xFF7440DB)],
    <Color>[Color(0xFF14181F), Color(0xFF3C4658)],
    <Color>[Color(0xFF6B3A05), Color(0xFFB8650B)],
  ];

  static LinearGradient storyGradient(int index) {
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: storyInks[index.abs() % storyInks.length],
    );
  }

  /// An accent colour adjusted so small text and icons stay readable on a tint
  /// of the same colour, in either theme.
  static Color readableAccent(Color accent, Brightness brightness) {
    return brightness == Brightness.dark
        ? Color.lerp(accent, Colors.white, 0.45)!
        : Color.lerp(accent, Colors.black, 0.3)!;
  }

  /// Stable avatar colour for a person, so they look the same everywhere.
  static Color personColor(String seed) {
    const List<Color> options = <Color>[
      Color(0xFF2A3FE5),
      Color(0xFF0B7A6B),
      Color(0xFFC2402C),
      Color(0xFF7440DB),
      Color(0xFF0A7198),
      Color(0xFF9A5B08),
      Color(0xFFB02A6B),
    ];
    int hash = 7;
    for (final int unit in seed.codeUnits) {
      hash = (hash * 31 + unit) & 0x3FFFFFFF;
    }
    return options[hash % options.length];
  }
}
