import 'package:flutter/material.dart';

import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';

/// Structured Phase 1 module foundation screen presenting planned capabilities
/// and empty states cleanly without fabricating dummy user records.
class ModuleFoundationView extends StatelessWidget {
  const ModuleFoundationView({
    required this.title,
    required this.subtitle,
    required this.phaseBadge,
    required this.heroIcon,
    required this.accentColor,
    required this.capabilities,
    required this.emptyStateTitle,
    required this.emptyStateDescription,
    this.trailingAppBarActions,
    this.headerAction,
    super.key,
  });

  final String title;
  final String subtitle;
  final String phaseBadge;
  final IconData heroIcon;
  final Color accentColor;
  final List<({IconData icon, String title, String description})> capabilities;
  final String emptyStateTitle;
  final String emptyStateDescription;
  final List<Widget>? trailingAppBarActions;
  final Widget? headerAction;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isWide = ResponsiveLayout.isTabletOrLarger(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: trailingAppBarActions,
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: ResponsiveLayout.maxContentWidth,
            ),
            child: ListView(
              padding: ResponsiveLayout.horizontalPagePadding(context).add(
                const EdgeInsets.only(
                  top: AppSpacing.sm,
                  bottom: AppSpacing.xxl,
                ),
              ),
              children: <Widget>[
                UniSphereCard(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: accentColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusMd,
                              ),
                            ),
                            child: Icon(
                              heroIcon,
                              color: accentColor,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                StatusBadge(
                                  label: phaseBadge,
                                  color: accentColor,
                                  icon: Icons.layers_outlined,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(title, style: textTheme.headlineSmall),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(subtitle, style: textTheme.bodyLarge),
                      if (headerAction != null) ...<Widget>[
                        const SizedBox(height: AppSpacing.md),
                        headerAction!,
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                UniSphereCard(
                  child: UniSphereEmptyState(
                    icon: heroIcon,
                    title: emptyStateTitle,
                    description: emptyStateDescription,
                    compact: true,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Module Architecture & Planned Capabilities',
                  style: textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                if (isWide)
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: capabilities.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: AppSpacing.sm,
                      crossAxisSpacing: AppSpacing.sm,
                      mainAxisExtent: 112,
                    ),
                    itemBuilder: (BuildContext context, int index) {
                      return _CapabilityTile(
                        item: capabilities[index],
                        accentColor: accentColor,
                      );
                    },
                  )
                else
                  ...capabilities.map(
                    (({IconData icon, String title, String description}) item) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: _CapabilityTile(
                          item: item,
                          accentColor: accentColor,
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CapabilityTile extends StatelessWidget {
  const _CapabilityTile({
    required this.item,
    required this.accentColor,
  });

  final ({IconData icon, String title, String description}) item;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return UniSphereCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
            child: Icon(item.icon, size: 20, color: accentColor),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(item.title, style: textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  item.description,
                  maxLines: 2,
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
