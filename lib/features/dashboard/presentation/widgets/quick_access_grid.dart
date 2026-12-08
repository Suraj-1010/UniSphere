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
      title: 'Settings',
      subtitle: 'Theme & currency',
      route: AppRoutes.settings,
      icon: Icons.tune_rounded,
      accentColor: AppColors.info,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final ScreenSizeClass sizeClass = ResponsiveLayout.sizeClassOf(context);
    final int crossAxisCount = switch (sizeClass) {
      ScreenSizeClass.compact => 2,
      ScreenSizeClass.medium => 3,
      ScreenSizeClass.expanded => 6,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const UniSphereSectionHeader(
          title: 'Quick Access',
          subtitle: 'Jump straight into UniSphere student tools',
        ),
        const SizedBox(height: AppSpacing.sm),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _shortcuts.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: AppSpacing.sm,
            crossAxisSpacing: AppSpacing.sm,
            mainAxisExtent: 88,
          ),
          itemBuilder: (BuildContext context, int index) {
            final ModuleShortcut shortcut = _shortcuts[index];
            return _ShortcutTile(shortcut: shortcut);
          },
        ),
      ],
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({required this.shortcut});

  final ModuleShortcut shortcut;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return UniSphereCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm + 2,
        vertical: AppSpacing.sm,
      ),
      onTap: () => context.push(shortcut.route),
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: shortcut.accentColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
            child: Icon(
              shortcut.icon,
              color: shortcut.accentColor,
              size: 22,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  shortcut.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  shortcut.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
