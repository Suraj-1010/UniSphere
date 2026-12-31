import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/core/utils/ui_feedback.dart';
import 'package:unisphere/features/community/domain/entities/community_entities.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';

/// Tap to like. Press and hold (or right-click) for all five reactions.
class ReactionButton extends ConsumerWidget {
  const ReactionButton(this.post, {super.key});

  final CommunityPostEntity post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final PostReaction? mine = post.reactionOf(
      ref.watch(communityRepositoryProvider).activeUserId,
    );

    Future<void> react(PostReaction r) => guardUi(
      context,
      () => ref.read(communityPostsProvider.notifier).react(post, r),
    );

    return MenuAnchor(
      alignmentOffset: const Offset(0, 6),
      style: const MenuStyle(
        shape: WidgetStatePropertyAll<OutlinedBorder>(StadiumBorder()),
        padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
          EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        ),
      ),
      menuChildren: <Widget>[
        Builder(
          builder: (BuildContext menuContext) => Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final PostReaction r in PostReaction.values)
                IconButton(
                  tooltip: r.label,
                  isSelected: r == mine,
                  style: IconButton.styleFrom(
                    backgroundColor: r == mine
                        ? AppColors.marker
                        : Colors.transparent,
                  ),
                  onPressed: () {
                    MenuController.maybeOf(menuContext)?.close();
                    react(r);
                  },
                  icon: Text(r.emoji, style: const TextStyle(fontSize: 22)),
                ),
            ],
          ),
        ),
      ],
      builder: (_, MenuController menu, _) {
        return PostAction(
          tooltip: 'Like post',
          count: post.likeCount,
          active: mine != null,
          activeColor: AppColors.coral,
          onTap: () => react(mine ?? PostReaction.like),
          onLongPress: menu.open,
          icon: mine == null
              ? Icon(
                  Icons.favorite_border_rounded,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                )
              : mine == PostReaction.like
              ? const Icon(
                  Icons.favorite_rounded,
                  size: 20,
                  color: AppColors.coral,
                )
              : Text(mine.emoji, style: const TextStyle(fontSize: 17)),
        );
      },
    );
  }
}

/// One item in a post's action row: an icon with an optional count.
class PostAction extends StatelessWidget {
  const PostAction({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.onLongPress,
    this.count = 0,
    this.active = false,
    this.activeColor,
    super.key,
  });

  final String tooltip;
  final Widget icon;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final int count;
  final bool active;
  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      triggerMode: onLongPress == null
          ? TooltipTriggerMode.longPress
          : TooltipTriggerMode.manual,
      child: Semantics(
        button: true,
        label: count > 0 ? '$tooltip, $count' : tooltip,
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          onLongPress: onLongPress,
          onSecondaryTap: onLongPress,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40, minWidth: 40),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  icon,
                  if (count > 0) ...<Widget>[
                    const SizedBox(width: 5),
                    Text(
                      '$count',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: active
                            ? activeColor
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
