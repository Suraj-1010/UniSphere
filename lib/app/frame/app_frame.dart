import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:unisphere/app/frame/app_destinations.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/app/theme/app_typography.dart';
import 'package:unisphere/app/theme/theme_controller.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/widgets/unisphere_logo.dart';
import 'package:unisphere/features/community/domain/community_repository.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/shared/widgets/person_avatar.dart';

/// Tells descendants whether side navigation is on screen, so the phone bottom
/// bar and fallback back buttons know when to step aside.
class AppFrameScope extends InheritedWidget {
  const AppFrameScope({
    required this.hasSideNavigation,
    required super.child,
    super.key,
  });

  final bool hasSideNavigation;

  static bool hasSideNavigationOf(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<AppFrameScope>()
            ?.hasSideNavigation ??
        false;
  }

  @override
  bool updateShouldNotify(AppFrameScope oldWidget) =>
      hasSideNavigation != oldWidget.hasSideNavigation;
}

/// Responsive navigation frame that sits *outside* the router's navigator:
/// nothing on phones, a 72px rail on tablets and a full sidebar on desktops.
///
/// Each page is given a [MediaQuery] with its real content width, so layouts
/// inside never need to know the frame exists.
class AppFrame extends ConsumerStatefulWidget {
  const AppFrame({required this.router, required this.child, super.key});

  static const double railBreakpoint = 600;
  static const double sidebarBreakpoint = 1100;
  static const double railWidth = 72;
  static const double sidebarWidth = 248;

  final GoRouter router;
  final Widget child;

  /// Space taken by side navigation for a window [width].
  static double navigationWidthFor(double width) {
    if (width >= sidebarBreakpoint) {
      return sidebarWidth;
    }
    return width >= railBreakpoint ? railWidth : 0;
  }

  @override
  ConsumerState<AppFrame> createState() => _AppFrameState();
}

class _AppFrameState extends ConsumerState<AppFrame> {
  String _path = AppRoutes.home;

  /// Browsers hand over keyboard focus before the first layout, and choosing
  /// between several focusable items needs their positions.
  bool _hasBeenLaidOut = false;

  @override
  void initState() {
    super.initState();
    widget.router.routerDelegate.addListener(_onRouteChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() => _hasBeenLaidOut = true);
      }
    });
  }

  @override
  void didUpdateWidget(AppFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.router != widget.router) {
      oldWidget.router.routerDelegate.removeListener(_onRouteChanged);
      widget.router.routerDelegate.addListener(_onRouteChanged);
    }
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_onRouteChanged);
    super.dispose();
  }

  void _onRouteChanged() {
    // The router can notify while it is building; never rebuild mid-frame.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncPath());
      return;
    }
    _syncPath();
  }

  void _syncPath() {
    if (!mounted ||
        widget.router.routerDelegate.currentConfiguration.isEmpty) {
      return;
    }
    final String next = widget.router.state.uri.path;
    if (next != _path) {
      setState(() => _path = next);
    }
  }

  bool get _isFullBleed =>
      _path.startsWith(AppRoutes.auth) || _path == AppRoutes.profileSetup;

  @override
  Widget build(BuildContext context) {
    final MediaQueryData media = MediaQuery.of(context);
    final double navWidth = _isFullBleed
        ? 0
        : AppFrame.navigationWidthFor(media.size.width);
    final bool hasNav = navWidth > 0;

    return AppFrameScope(
      hasSideNavigation: hasNav,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (hasNav)
            SizedBox(
              width: navWidth,
              child: ExcludeFocus(
                excluding: !_hasBeenLaidOut,
                child: navWidth == AppFrame.sidebarWidth
                    ? _Sidebar(path: _path, router: widget.router)
                    : _Rail(path: _path, router: widget.router),
              ),
            ),
          Expanded(
            // The key keeps the navigator alive when the window crosses a
            // breakpoint and the navigation beside it appears or disappears.
            key: const ValueKey<String>('app-frame-content'),
            child: MediaQuery(
              data: media.copyWith(
                size: Size(media.size.width - navWidth, media.size.height),
                padding: hasNav ? media.padding.copyWith(left: 0) : null,
              ),
              child: widget.child,
            ),
          ),
        ],
      ),
    );
  }
}

int _watchUnread(WidgetRef ref) {
  try {
    ref.read(preferencesServiceProvider);
    return ref.watch(unreadConversationCountProvider);
  } on Object {
    return 0;
  }
}

class _Rail extends ConsumerWidget {
  const _Rail({required this.path, required this.router});

  final String path;
  final GoRouter router;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final int unread = _watchUnread(ref);

    return Material(
      color: scheme.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(right: BorderSide(color: scheme.outline)),
        ),
        child: SafeArea(
          right: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Column(
              children: <Widget>[
                const _RailLogo(),
                const SizedBox(height: AppSpacing.sm),
                for (final AppDestination d in AppDestinations.rail)
                  _RailItem(
                    destination: d,
                    selected: d.matches(path),
                    badge: d == AppDestinations.messages ? unread : 0,
                    onTap: () => router.go(d.route),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RailLogo extends StatelessWidget {
  const _RailLogo();

  @override
  Widget build(BuildContext context) {
    // A plain mark, so the dashboard keeps its single labelled logo.
    return const ExcludeSemantics(child: UniSphereLogo(size: 36));
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.destination,
    required this.selected,
    required this.badge,
    required this.onTap,
  });

  final AppDestination destination;
  final bool selected;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: <Widget>[
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                width: 48,
                height: 30,
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.marker
                      : AppColors.marker.withValues(alpha: 0),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Badge(
                  isLabelVisible: badge > 0,
                  label: Text('$badge'),
                  offset: const Offset(-4, 0),
                  child: Center(
                    child: Icon(
                      selected ? destination.selectedIcon : destination.icon,
                      size: 21,
                      color: selected
                          ? AppColors.onMarker
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                destination.label,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: AppTypography.textFamily,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar({required this.path, required this.router});

  final String path;
  final GoRouter router;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final int unread = _watchUnread(ref);
    final CommunityRepository me = ref.watch(communityRepositoryProvider);

    return Material(
      color: scheme.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(right: BorderSide(color: scheme.outline)),
        ),
        child: SafeArea(
          right: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 16, 12),
                child: Row(
                  children: <Widget>[
                    const ExcludeSemantics(child: UniSphereLogo(size: 34)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'UniSphere',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontSize: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                child: _SearchEntry(onTap: () => router.go(AppRoutes.search)),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  children: <Widget>[
                    for (final MapEntry<String, List<AppDestination>> group
                        in AppDestinations.sidebar.entries) ...<Widget>[
                      if (group.key.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 16, 12, 6),
                          child: Text(
                            group.key,
                            style: theme.textTheme.labelMedium,
                          ),
                        ),
                      for (final AppDestination d in group.value)
                        _SidebarItem(
                          destination: d,
                          selected: d.matches(path),
                          badge: d == AppDestinations.messages ? unread : 0,
                          onTap: () => router.go(d.route),
                        ),
                    ],
                  ],
                ),
              ),
              Divider(color: scheme.outline),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 8, 10),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusMd,
                        ),
                        onTap: () => router.go(AppRoutes.profile),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Row(
                            children: <Widget>[
                              PersonAvatar(
                                userId: me.activeUserId,
                                name: me.activeUserName,
                                radius: 17,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      me.activeUserName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleSmall,
                                    ),
                                    Text(
                                      'Profile',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    _SidebarIcon(
                      label: 'Toggle dark mode',
                      icon: theme.brightness == Brightness.dark
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined,
                      onTap: () => ref
                          .read(themeModeProvider.notifier)
                          .cycleBrightness(theme.brightness),
                    ),
                    _SidebarIcon(
                      label: 'Settings',
                      icon: Icons.settings_outlined,
                      onTap: () => router.go(AppRoutes.settings),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchEntry extends StatelessWidget {
  const _SearchEntry({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: <Widget>[
              Icon(
                Icons.search_rounded,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Search campus',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.destination,
    required this.selected,
    required this.badge,
    required this.onTap,
  });

  final AppDestination destination;
  final bool selected;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final BorderRadius radius = BorderRadius.circular(12);
    final Color ink = selected ? AppColors.onMarker : scheme.onSurface;

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? AppColors.marker : Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                children: <Widget>[
                  Icon(
                    selected ? destination.selectedIcon : destination.icon,
                    size: 20,
                    color: selected ? ink : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      destination.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTypography.textFamily,
                        fontSize: 14.5,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: ink,
                      ),
                    ),
                  ),
                  if (badge > 0) Badge(label: Text('$badge')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarIcon extends StatelessWidget {
  const _SidebarIcon({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // No Tooltip here: the frame lives above the Overlay it would need.
    return Semantics(
      button: true,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 20,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(
            icon,
            size: 20,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// Back affordance for pages that can be opened straight from a shared link on
/// a phone, where there is nothing to pop. Returns null when the default
/// [AppBar] behaviour is already right.
Widget? appBarFallbackLeading(BuildContext context, String fallbackRoute) {
  if (AppFrameScope.hasSideNavigationOf(context) || context.canPop()) {
    return null;
  }
  return IconButton(
    tooltip: 'Back',
    icon: const Icon(Icons.arrow_back_rounded),
    onPressed: () => context.go(fallbackRoute),
  );
}
