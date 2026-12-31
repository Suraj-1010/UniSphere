import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/features/community/domain/community_repository.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/social/domain/social_entities.dart';
import 'package:unisphere/features/social/presentation/providers/social_providers.dart';
import 'package:unisphere/features/social/presentation/widgets/story_composer.dart';
import 'package:unisphere/shared/widgets/person_avatar.dart';

/// Horizontal strip of stories. The first bubble is always mine.
class StoriesRow extends ConsumerWidget {
  const StoriesRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CommunityRepository me = ref.watch(communityRepositoryProvider);
    final List<StoryGroup> groups = ref.watch(storyGroupsProvider);
    final Set<String> seen = ref.watch(seenStoriesProvider);
    final bool iHaveStory =
        groups.isNotEmpty && groups.first.authorId == me.activeUserId;
    final List<StoryGroup> others = iHaveStory
        ? groups.skip(1).toList()
        : groups;

    return SizedBox(
      height: 100,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        children: <Widget>[
          _Bubble(
            userId: me.activeUserId,
            name: me.activeUserName,
            label: 'Your story',
            semanticLabel: iHaveStory ? 'View your story' : 'Add to your story',
            ring: iHaveStory ? _Ring.unseen : _Ring.none,
            onAdd: () => showStoryComposer(context),
            onTap: iHaveStory
                ? () => context.push(AppRoutes.storyPath(me.activeUserId))
                : () => showStoryComposer(context),
          ),
          for (final StoryGroup g in others)
            _Bubble(
              userId: g.authorId,
              name: g.authorName,
              label: g.authorName.split(' ').first,
              semanticLabel: 'Story by ${g.authorName}',
              ring: g.isSeen(seen) ? _Ring.seen : _Ring.unseen,
              onTap: () => context.push(AppRoutes.storyPath(g.authorId)),
            ),
        ],
      ),
    );
  }
}

enum _Ring { none, seen, unseen }

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.userId,
    required this.name,
    required this.label,
    required this.semanticLabel,
    required this.ring,
    required this.onTap,
    this.onAdd,
  });

  final String userId;
  final String name;
  final String label;
  final String semanticLabel;
  final _Ring ring;
  final VoidCallback onTap;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: SizedBox(
          width: 76,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        width: 2.5,
                        color: switch (ring) {
                          _Ring.none => Colors.transparent,
                          _Ring.seen => scheme.outline,
                          _Ring.unseen => scheme.primary,
                        },
                      ),
                    ),
                    child: PersonAvatar(userId: userId, name: name, radius: 26),
                  ),
                  if (onAdd != null)
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: GestureDetector(
                        onTap: onAdd,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: scheme.primary,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: scheme.surface,
                              width: 2.5,
                            ),
                          ),
                          child: Icon(
                            Icons.add_rounded,
                            size: 15,
                            color: scheme.onPrimary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: TextScaler.noScaling,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
