import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/app/frame/app_frame.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_typography.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';

/// Phone bottom navigation shell. On tablets and desktops the rail or sidebar
/// in `AppFrame` takes over and this renders only the active branch.
///
/// 1. Home
/// 2. Study
/// 3. Academic
/// 4. Community
/// 5. Profile
class NavigationShellScaffold extends StatelessWidget {
  const NavigationShellScaffold({
    required this.navigationShell,
    super.key,
  });

  final StatefulNavigationShell navigationShell;

  void _onDestinationSelected(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    if (AppFrameScope.hasSideNavigationOf(context)) {
      return navigationShell;
    }

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double width = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : ResponsiveLayout.screenWidthOf(context);
          final bool isCompact = width < ResponsiveLayout.compactNavMaxWidth;
          final double barHeight = isCompact ? 62 : 70;
          final double iconSize = isCompact ? 20 : 24;
          final double labelFontSize = isCompact ? 10.5 : 12;

          final NavigationBarThemeData adaptedNavTheme = theme
              .navigationBarTheme
              .copyWith(
                height: barHeight,
                labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((
                  Set<WidgetState> states,
                ) {
                  final bool selected = states.contains(WidgetState.selected);
                  return TextStyle(
                    fontFamily: AppTypography.textFamily,
                    fontSize: labelFontSize,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    overflow: TextOverflow.ellipsis,
                    color: selected
                        ? scheme.onSurface
                        : scheme.onSurfaceVariant,
                  );
                }),
                iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((
                  Set<WidgetState> states,
                ) {
                  final bool selected = states.contains(WidgetState.selected);
                  return IconThemeData(
                    size: iconSize,
                    color: selected
                        ? AppColors.onMarker
                        : scheme.onSurfaceVariant,
                  );
                }),
              );

          return DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: scheme.outline),
              ),
            ),
            child: NavigationBarTheme(
              data: adaptedNavTheme,
              child: NavigationBar(
                height: barHeight,
                selectedIndex: navigationShell.currentIndex,
                onDestinationSelected: _onDestinationSelected,
                destinations: <NavigationDestination>[
                  NavigationDestination(
                    icon: Icon(Icons.home_outlined, size: iconSize),
                    selectedIcon: Icon(Icons.home_rounded, size: iconSize),
                    label: 'Home',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.auto_stories_outlined, size: iconSize),
                    selectedIcon: Icon(
                      Icons.auto_stories_rounded,
                      size: iconSize,
                    ),
                    label: 'Study',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.school_outlined, size: iconSize),
                    selectedIcon: Icon(Icons.school_rounded, size: iconSize),
                    label: 'Academic',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.forum_outlined, size: iconSize),
                    selectedIcon: Icon(Icons.forum_rounded, size: iconSize),
                    label: 'Community',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.person_outline_rounded, size: iconSize),
                    selectedIcon: Icon(Icons.person_rounded, size: iconSize),
                    label: 'Profile',
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
