import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/app/theme/theme_controller.dart';
import 'package:unisphere/core/constants/app_constants.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/dashboard/domain/entities/dashboard_overview.dart';

/// Top bar and hero profile summary card for the Student Dashboard.
class DashboardGreetingHeader extends ConsumerWidget {
  const DashboardGreetingHeader({
    required this.overview,
    super.key,
  });

  final DashboardOverview overview;

  static const LinearGradient darkHeroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[
      Color(0xFF14171D),
      Color(0xFF1C2029),
      Color(0xFF13161C),
    ],
  );

  static const Color darkHeroBorderColor = Color(0xFF2B303C);
  static const Color heroActionForegroundColor = Color(0xFF111827);

  int _watchActiveConversationCount(WidgetRef ref) {
    try {
      ref.read(preferencesServiceProvider);
      return ref.watch(conversationsProvider).value?.length ?? 0;
    } on Object {
      return 0;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Brightness brightness = Theme.of(context).brightness;
    final bool isDark = brightness == Brightness.dark;
    final bool isCompactHeader = ResponsiveLayout.isNarrowHeader(context);
    final bool isUltraCompact = ResponsiveLayout.isUltraCompact(context);

    final double emblemSize = isCompactHeader ? 34 : 42;
    final double emblemIconSize = isCompactHeader ? 18 : 22;
    final double actionIconSize = isCompactHeader ? 20 : 22;
    final double actionButtonExtent = isCompactHeader ? 36 : 40;
    final int activeConversations = _watchActiveConversationCount(ref);

    final DateTime now = DateTime.now();
    final String greeting = DateTimeFormatter.greetingForHour(now.hour);
    final String formattedDate = DateTimeFormatter.formatFullDate(now);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Container(
              width: emblemSize,
              height: emblemSize,
              decoration: BoxDecoration(
                gradient: isDark ? darkHeroGradient : AppColors.heroGradient,
                borderRadius: BorderRadius.circular(
                  isCompactHeader ? AppSpacing.radiusSm : AppSpacing.radiusMd,
                ),
                border: isDark ? Border.all(color: darkHeroBorderColor) : null,
              ),
              child: Icon(
                Icons.hub_rounded,
                color: Colors.white,
                size: emblemIconSize,
              ),
            ),
            SizedBox(width: isUltraCompact ? AppSpacing.xs : AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    AppConstants.appName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleLarge?.copyWith(
                      fontSize: isUltraCompact
                          ? 17
                          : (isCompactHeader ? 18.5 : null),
                    ),
                  ),
                  Text(
                    formattedDate,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: isUltraCompact ? 11 : null,
                    ),
                  ),
                ],
              ),
            ),
            _HeaderActionButton(
              tooltip: 'Student & Teacher Chat',
              extent: actionButtonExtent,
              iconSize: actionIconSize,
              onPressed: () => context.push(AppRoutes.messages),
              icon: Badge(
                isLabelVisible: activeConversations > 0,
                label: Text('$activeConversations'),
                child: Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: actionIconSize,
                ),
              ),
            ),
            _HeaderActionButton(
              tooltip: isDark ? 'Switch to light mode' : 'Switch to dark mode',
              extent: actionButtonExtent,
              iconSize: actionIconSize,
              onPressed: () {
                ref
                    .read(themeModeProvider.notifier)
                    .cycleBrightness(brightness);
              },
              icon: Icon(
                isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                size: actionIconSize,
              ),
            ),
            _HeaderActionButton(
              tooltip: 'Notifications',
              extent: actionButtonExtent,
              iconSize: actionIconSize,
              onPressed: () => context.push(AppRoutes.notifications),
              icon: Badge(
                isLabelVisible: overview.unreadNotificationCount > 0,
                label: Text('${overview.unreadNotificationCount}'),
                child: Icon(
                  Icons.notifications_outlined,
                  size: actionIconSize,
                ),
              ),
            ),
            _HeaderActionButton(
              tooltip: 'Settings',
              extent: actionButtonExtent,
              iconSize: actionIconSize,
              onPressed: () => context.push(AppRoutes.settings),
              icon: Icon(
                Icons.settings_outlined,
                size: actionIconSize,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: isDark ? darkHeroGradient : AppColors.heroGradient,
            borderRadius: BorderRadius.circular(
              isCompactHeader ? AppSpacing.radiusLg : AppSpacing.radiusXl,
            ),
            border: isDark ? Border.all(color: darkHeroBorderColor) : null,
            boxShadow: <BoxShadow>[
              if (isDark)
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.42),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                )
              else
                BoxShadow(
                  color: AppColors.primaryIndigo.withValues(alpha: 0.22),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
            ],
          ),
          child: Padding(
            padding: EdgeInsets.all(
              isCompactHeader ? AppSpacing.md : AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    CircleAvatar(
                      radius: isCompactHeader ? 22 : 26,
                      backgroundColor: isDark
                          ? const Color(0xFF252A36)
                          : Colors.white.withValues(alpha: 0.2),
                      child: Icon(
                        Icons.school_rounded,
                        color: Colors.white,
                        size: isCompactHeader ? 22 : 26,
                      ),
                    ),
                    SizedBox(
                      width: isCompactHeader ? AppSpacing.sm : AppSpacing.md,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            overview.studentDisplayName != null
                                ? '$greeting, ${overview.studentDisplayName}!'
                                : '$greeting, Student!',
                            style: textTheme.headlineSmall?.copyWith(
                              color: Colors.white,
                              fontSize: isUltraCompact
                                  ? 18
                                  : (isCompactHeader ? 20 : null),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            overview.universityName ?? AppConstants.appTagline,
                            style: textTheme.bodyMedium?.copyWith(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: isCompactHeader ? 13 : null,
                            ),
                          ),
                          if (overview.departmentAndCourse != null) ...<Widget>[
                            const SizedBox(height: 2),
                            Text(
                              overview.departmentAndCourse!,
                              style: textTheme.bodySmall?.copyWith(
                                color: Colors.white.withValues(alpha: 0.8),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompactHeader ? AppSpacing.sm : AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF1E222D)
                        : Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: isDark
                        ? Border.all(color: const Color(0xFF2E3442))
                        : null,
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        overview.isAuthenticated
                            ? Icons.verified_user_outlined
                            : Icons.account_circle_outlined,
                        color: Colors.white,
                        size: isCompactHeader ? 18 : 20,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          overview.isAuthenticated
                              ? 'Student profile synced'
                              : 'Not signed in • Local workspace active',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: isCompactHeader ? 12 : 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      if (!overview.isAuthenticated)
                        FilledButton.tonal(
                          onPressed: () => context.push(AppRoutes.auth),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: heroActionForegroundColor,
                            visualDensity: VisualDensity.compact,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                            ),
                          ),
                          child: const Text(
                            'Sign In',
                            style: TextStyle(
                              color: heroActionForegroundColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        )
                      else
                        FilledButton.tonal(
                          onPressed: () => context.push(AppRoutes.profileEdit),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: heroActionForegroundColor,
                            visualDensity: VisualDensity.compact,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                            ),
                          ),
                          child: const Text(
                            'Edit Profile',
                            style: TextStyle(
                              color: heroActionForegroundColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _HeaderActionButton extends StatelessWidget {
  const _HeaderActionButton({
    required this.tooltip,
    required this.extent,
    required this.iconSize,
    required this.onPressed,
    required this.icon,
  });

  final String tooltip;
  final double extent;
  final double iconSize;
  final VoidCallback onPressed;
  final Widget icon;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      iconSize: iconSize,
      padding: EdgeInsets.zero,
      constraints: BoxConstraints.tightFor(width: extent, height: extent),
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: icon,
    );
  }
}
