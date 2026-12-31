import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_section_header.dart';
import 'package:unisphere/shared/models/module_shortcut.dart';

/// Quick-access launcher tiles for ecosystem features outside the 5 bottom tabs.
class QuickAccessGrid extends StatelessWidget {
  const QuickAccessGrid({super.key});

  static const double compactTileThreshold = 190;

  static const List<ModuleShortcut> _shortcuts = <ModuleShortcut>[
    ModuleShortcut(
      title: 'Student Wallet',
      subtitle: 'Budgets & expenses',
      route: AppRoutes.wallet,
      icon: Icons.account_balance_wallet_rounded,
      accentColor: AppColors.primaryBlue,
    ),
    ModuleShortcut(
      title: 'Marketplace',
      subtitle: 'Buy & sell gear',
      route: AppRoutes.marketplace,
      icon: Icons.storefront_rounded,
      accentColor: AppColors.accentPurple,
    ),
    ModuleShortcut(
      title: 'Skill Exchange',
      subtitle: 'Peer tutoring',
      route: AppRoutes.skillExchange,
      icon: Icons.handshake_rounded,
      accentColor: AppColors.success,
    ),
    ModuleShortcut(
      title: 'AI Assistant',
      subtitle: 'Study copilot',
      route: AppRoutes.aiAssistant,
      icon: Icons.auto_awesome_rounded,
      accentColor: AppColors.primaryIndigo,
    ),
    ModuleShortcut(
      title: 'Exam Center',
      subtitle: 'Quizzes & prep',
      route: AppRoutes.examinations,
      icon: Icons.quiz_rounded,
      accentColor: AppColors.warning,
    ),
    ModuleShortcut(
      title: 'GPA Calculator',
      subtitle: 'Plan your grades',
      route: AppRoutes.gpa,
      icon: Icons.calculate_rounded,
      accentColor: AppColors.info,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const UniSphereSectionHeader(
          title: 'Quick Access',
          subtitle: 'Jump straight into UniSphere student tools',
        ),
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double availableWidth = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : ResponsiveLayout.screenWidthOf(context);
            final int crossAxisCount =
                ResponsiveLayout.quickAccessColumnsForWidth(availableWidth);
            final double spacing = availableWidth < 400
                ? AppSpacing.xs
                : AppSpacing.sm;
            final double tileWidth = ResponsiveLayout.tileWidthForGrid(
              availableWidth: availableWidth,
              columns: crossAxisCount,
              spacing: spacing,
            );
            final bool isCompactTile = tileWidth < compactTileThreshold;

            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _shortcuts.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                mainAxisSpacing: spacing,
                crossAxisSpacing: spacing,
                mainAxisExtent: isCompactTile ? 78 : 88,
              ),
              itemBuilder: (BuildContext context, int index) {
                final ModuleShortcut shortcut = _shortcuts[index];
                return _ShortcutTile(
                  shortcut: shortcut,
                  isCompact: isCompactTile,
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({
    required this.shortcut,
    required this.isCompact,
  });

  final ModuleShortcut shortcut;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final double iconBoxSize = isCompact ? 34 : 42;
    final double iconSize = isCompact ? 18 : 22;

    return UniSphereCard(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 10 : AppSpacing.sm + 2,
        vertical: isCompact ? AppSpacing.xs : AppSpacing.sm,
      ),
      onTap: () => context.push(shortcut.route),
      child: Row(
        children: <Widget>[
          Container(
            width: iconBoxSize,
            height: iconBoxSize,
            decoration: BoxDecoration(
              color: shortcut.accentColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
            child: Icon(
              shortcut.icon,
              color: AppColors.readableAccent(
                shortcut.accentColor,
                Theme.of(context).brightness,
              ),
              size: iconSize,
            ),
          ),
          SizedBox(width: isCompact ? AppSpacing.xs : AppSpacing.sm),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  shortcut.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall?.copyWith(
                    fontSize: isCompact ? 12.5 : 14,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  shortcut.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: isCompact ? 11 : 12,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
