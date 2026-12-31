import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unisphere/core/utils/ui_feedback.dart';
import 'package:unisphere/features/social/presentation/providers/social_providers.dart';

class FollowButton extends ConsumerWidget {
  const FollowButton({required this.userId, this.compact = false, super.key});

  final String userId;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool following =
        ref.watch(followingProvider).value?.contains(userId) ?? false;
    final ButtonStyle style = ButtonStyle(
      visualDensity: compact ? VisualDensity.compact : null,
      minimumSize: WidgetStatePropertyAll<Size>(Size(0, compact ? 36 : 44)),
      padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
        EdgeInsets.symmetric(horizontal: 16),
      ),
    );
    void toggle() => guardUi(
      context,
      () => ref.read(followingProvider.notifier).toggle(userId),
    );

    return following
        ? OutlinedButton(
            style: style,
            onPressed: toggle,
            child: const Text('Following'),
          )
        : FilledButton(
            style: style,
            onPressed: toggle,
            child: const Text('Follow'),
          );
  }
}
