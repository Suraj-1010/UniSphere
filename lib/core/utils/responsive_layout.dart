import 'package:flutter/widgets.dart';

/// Screen size breakpoints supporting narrow phones, standard phones,
/// foldables, tablets/iPads, and wide desktop viewports.
enum ScreenSizeClass { compact, medium, expanded }

abstract final class ResponsiveLayout {
  static const double ultraCompactMaxWidth = 360;
  static const double compactNavMaxWidth = 380;
  static const double narrowHeaderMaxWidth = 420;
  static const double compactMaxWidth = 600;
  static const double mediumMaxWidth = 1024;
  static const double maxContentWidth = 1120;

  static double screenWidthOf(BuildContext context) =>
      MediaQuery.sizeOf(context).width;

  static bool isUltraCompact(BuildContext context) =>
      screenWidthOf(context) < ultraCompactMaxWidth;

  static bool isCompactNav(BuildContext context) =>
      screenWidthOf(context) < compactNavMaxWidth;

  static bool isNarrowHeader(BuildContext context) =>
      screenWidthOf(context) < narrowHeaderMaxWidth;

  static ScreenSizeClass sizeClassOf(BuildContext context) {
    final double width = screenWidthOf(context);
    if (width < compactMaxWidth) {
      return ScreenSizeClass.compact;
    }
    if (width < mediumMaxWidth) {
      return ScreenSizeClass.medium;
    }
    return ScreenSizeClass.expanded;
  }

  static bool isTabletOrLarger(BuildContext context) =>
      sizeClassOf(context) != ScreenSizeClass.compact;

  static EdgeInsets horizontalPagePadding(BuildContext context) {
    if (isUltraCompact(context)) {
      return const EdgeInsets.symmetric(horizontal: 12);
    }
    return switch (sizeClassOf(context)) {
      ScreenSizeClass.compact => const EdgeInsets.symmetric(horizontal: 16),
      ScreenSizeClass.medium => const EdgeInsets.symmetric(horizontal: 24),
      ScreenSizeClass.expanded => const EdgeInsets.symmetric(horizontal: 32),
    };
  }

  /// Calculates optimal column count for Quick Access tiles from actual
  /// container width so titles and icons never squish or truncate mid-word.
  static int quickAccessColumnsForWidth(double availableWidth) {
    if (availableWidth < 320) {
      return 1;
    }
    if (availableWidth < 640) {
      return 2;
    }
    if (availableWidth < 1200) {
      return 3;
    }
    return 6;
  }

  /// Computes individual tile width inside a fixed-column grid.
  static double tileWidthForGrid({
    required double availableWidth,
    required int columns,
    required double spacing,
  }) {
    if (columns <= 1) {
      return availableWidth;
    }
    return (availableWidth - (spacing * (columns - 1))) / columns;
  }
}
