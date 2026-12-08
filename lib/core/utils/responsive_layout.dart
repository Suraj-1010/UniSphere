import 'package:flutter/widgets.dart';

/// Screen size breakpoints supporting phones, foldables, and tablets/iPads.
enum ScreenSizeClass { compact, medium, expanded }

abstract final class ResponsiveLayout {
  static const double compactMaxWidth = 600;
  static const double mediumMaxWidth = 1024;
  static const double maxContentWidth = 1120;

  static ScreenSizeClass sizeClassOf(BuildContext context) {
    final double width = MediaQuery.sizeOf(context).width;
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
    return switch (sizeClassOf(context)) {
      ScreenSizeClass.compact => const EdgeInsets.symmetric(horizontal: 16),
      ScreenSizeClass.medium => const EdgeInsets.symmetric(horizontal: 24),
      ScreenSizeClass.expanded => const EdgeInsets.symmetric(horizontal: 32),
    };
  }
}
