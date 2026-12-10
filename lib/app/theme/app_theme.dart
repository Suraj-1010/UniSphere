import 'package:flutter/material.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/app/theme/app_typography.dart';

/// Material 3 Light and True Neutral Dark theme definitions for UniSphere.
abstract final class AppTheme {
  static ThemeData get lightTheme {
    const ColorScheme colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.primaryIndigo,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFE0E7FF),
      onPrimaryContainer: Color(0xFF1E1B4B),
      secondary: AppColors.primaryBlue,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFDBEAFE),
      onSecondaryContainer: Color(0xFF1E3A8A),
      tertiary: AppColors.accentPurple,
      onTertiary: Colors.white,
      tertiaryContainer: Color(0xFFEDE9FE),
      onTertiaryContainer: Color(0xFF2E1065),
      error: AppColors.error,
      onError: Colors.white,
      surface: AppColors.lightSurface,
      onSurface: AppColors.lightTextPrimary,
      onSurfaceVariant: AppColors.lightTextSecondary,
      surfaceContainerHighest: AppColors.lightSurfaceVariant,
      surfaceTint: Colors.transparent,
      outline: AppColors.lightBorder,
      outlineVariant: AppColors.lightBorder,
    );

    return _buildBaseTheme(
      colorScheme: colorScheme,
      scaffoldBackground: AppColors.lightBackground,
      textTheme: AppTypography.buildTextTheme(
        AppColors.lightTextPrimary,
        AppColors.lightTextSecondary,
      ),
    );
  }

  static ThemeData get darkTheme {
    const ColorScheme colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppColors.primaryIndigoDark,
      onPrimary: Color(0xFF0A0E17),
      primaryContainer: Color(0xFF1E2638),
      onPrimaryContainer: Color(0xFFDCE7FF),
      secondary: AppColors.primaryBlueDark,
      onSecondary: Color(0xFF0A0E17),
      secondaryContainer: Color(0xFF1A2332),
      onSecondaryContainer: Color(0xFFDBEAFE),
      tertiary: AppColors.accentPurpleDark,
      onTertiary: Color(0xFF0A0E17),
      tertiaryContainer: Color(0xFF1B2028),
      onTertiaryContainer: Color(0xFFE2E8F0),
      error: Color(0xFFF87171),
      onError: Color(0xFF450A0A),
      surface: AppColors.darkSurface,
      onSurface: AppColors.darkTextPrimary,
      onSurfaceVariant: AppColors.darkTextSecondary,
      surfaceDim: Color(0xFF0A0A0C),
      surfaceBright: Color(0xFF22252D),
      surfaceContainerLowest: Color(0xFF0A0A0C),
      surfaceContainerLow: Color(0xFF101114),
      surfaceContainer: Color(0xFF131417),
      surfaceContainerHigh: Color(0xFF181A1F),
      surfaceContainerHighest: AppColors.darkSurfaceVariant,
      surfaceTint: Colors.transparent,
      outline: AppColors.darkBorder,
      outlineVariant: Color(0xFF22252D),
    );

    return _buildBaseTheme(
      colorScheme: colorScheme,
      scaffoldBackground: AppColors.darkBackground,
      textTheme: AppTypography.buildTextTheme(
        AppColors.darkTextPrimary,
        AppColors.darkTextSecondary,
      ),
    );
  }

  /// Adapts [base] typography and icon sizing proportionally to [viewportWidth]
  /// so text and icons stay visually balanced on compact screens.
  static ThemeData adaptForWidth(ThemeData base, double viewportWidth) {
    final double textScale = AppTypography.responsiveScaleForWidth(
      viewportWidth,
    );
    final double iconSize = AppTypography.responsiveIconSizeForWidth(
      viewportWidth,
    );
    if (textScale == 1.0 && iconSize == 24) {
      return base;
    }

    final ColorScheme colorScheme = base.colorScheme;
    final TextTheme scaledTextTheme = AppTypography.scaleTextTheme(
      base.textTheme,
      textScale,
    );
    final TextTheme scaledPrimaryTextTheme = AppTypography.scaleTextTheme(
      base.primaryTextTheme,
      textScale,
    );

    return base.copyWith(
      textTheme: scaledTextTheme,
      primaryTextTheme: scaledPrimaryTextTheme,
      iconTheme: base.iconTheme.copyWith(size: iconSize),
      primaryIconTheme: base.primaryIconTheme.copyWith(size: iconSize),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(iconSize: iconSize),
      ),
      appBarTheme: base.appBarTheme.copyWith(
        titleTextStyle: scaledTextTheme.titleLarge,
        iconTheme: (base.appBarTheme.iconTheme ??
                IconThemeData(color: colorScheme.onSurface))
            .copyWith(size: iconSize),
        actionsIconTheme: (base.appBarTheme.actionsIconTheme ??
                IconThemeData(color: colorScheme.onSurface))
            .copyWith(size: iconSize),
      ),
      navigationBarTheme: base.navigationBarTheme.copyWith(
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((
          Set<WidgetState> states,
        ) {
          final bool selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12 * textScale,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((
          Set<WidgetState> states,
        ) {
          final bool selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: iconSize,
            color: selected
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant,
          );
        }),
      ),
    );
  }

  static ThemeData _buildBaseTheme({
    required ColorScheme colorScheme,
    required Color scaffoldBackground,
    required TextTheme textTheme,
  }) {
    return ThemeData(
      useMaterial3: true,
      applyElevationOverlayColor: false,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackground,
      textTheme: textTheme,
      iconTheme: IconThemeData(
        color: colorScheme.onSurface,
        size: 24,
      ),
      primaryIconTheme: IconThemeData(
        color: colorScheme.primary,
        size: 24,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
        iconTheme: IconThemeData(
          color: colorScheme.onSurface,
          size: 24,
        ),
        actionsIconTheme: IconThemeData(
          color: colorScheme.onSurface,
          size: 24,
        ),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          side: BorderSide(color: colorScheme.outline),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          side: BorderSide(color: colorScheme.outline),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surface,
        modalBackgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppSpacing.radiusXl),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        surfaceTintColor: Colors.transparent,
        side: BorderSide(color: colorScheme.outline),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          side: BorderSide(color: colorScheme.outline),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colorScheme.primaryContainer,
        height: 70,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((
          Set<WidgetState> states,
        ) {
          final bool selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((
          Set<WidgetState> states,
        ) {
          final bool selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 24,
            color: selected
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant,
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: BorderSide(color: colorScheme.error),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outline,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colorScheme.surfaceContainerHighest,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurface,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          side: BorderSide(color: colorScheme.outline),
        ),
      ),
    );
  }
}
