import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/utils/ui_feedback.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/social/presentation/providers/social_providers.dart';

/// Offers example content while the app is offline and has none.
class LoadSampleCampusButton extends ConsumerWidget {
  const LoadSampleCampusButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(communityRepositoryProvider).isCloudBacked ||
        ref.watch(sampleCampusProvider)) {
      return const SizedBox.shrink();
    }
    return TextButton.icon(
      onPressed: () => guardUi(
        context,
        () => ref.read(sampleCampusProvider.notifier).load(),
      ),
      icon: const Icon(Icons.auto_awesome_mosaic_outlined, size: 18),
      label: const Text('Or look around a sample campus'),
    );
  }
}

/// Says plainly that sample content is on screen, and removes it in one tap.
class SampleCampusBanner extends ConsumerWidget {
  const SampleCampusBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(sampleCampusProvider)) {
      return const SizedBox.shrink();
    }
    final ThemeData theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        0,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      padding: const EdgeInsets.only(left: 14, right: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                'You are looking at sample content, saved only on this device.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ),
          TextButton(
            onPressed: () => guardUi(
              context,
              () => ref.read(sampleCampusProvider.notifier).remove(),
              success: 'Sample content removed',
            ),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
  }
}
