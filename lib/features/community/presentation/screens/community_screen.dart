import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:unisphere/app/frame/app_frame.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/core/widgets/unisphere_error_state.dart';
import 'package:unisphere/features/community/domain/entities/community_entities.dart';
import 'package:unisphere/features/community/domain/feed_ranking.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/community/presentation/providers/feed_providers.dart';
import 'package:unisphere/features/community/presentation/widgets/community_side_column.dart';
import 'package:unisphere/features/community/presentation/widgets/post_composer.dart';
import 'package:unisphere/features/community/presentation/widgets/post_tile.dart';
import 'package:unisphere/features/social/presentation/providers/social_providers.dart';
import 'package:unisphere/features/social/presentation/widgets/sample_campus_controls.dart';
import 'package:unisphere/features/social/presentation/widgets/stories_row.dart';
import 'package:unisphere/shared/widgets/moderation_sheets.dart';

/// Module 9: the campus feed. Stories on top, then posts sorted by For you,
/// Following or Saved, with a companion column on wide screens.
class CommunityScreen extends ConsumerWidget {
  const CommunityScreen({super.key});

  static const double _feedWidth = 620;
  static const double _sideWidth = 316;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final double width = ResponsiveLayout.screenWidthOf(context);
    final bool showSideColumn = width >= _feedWidth + _sideWidth + 64;
    final int unread = ref.watch(unreadConversationCountProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Student Community'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Search',
            onPressed: () => context.push(AppRoutes.search),
            icon: const Icon(Icons.search_rounded),
          ),
          IconButton(
            tooltip: 'Messages',
            onPressed: () => context.push(AppRoutes.messages),
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.chat_bubble_outline_rounded),
            ),
          ),
          PopupMenuButton<VoidCallback>(
            tooltip: 'More',
            onSelected: (VoidCallback action) => action(),
            itemBuilder: (_) => <PopupMenuEntry<VoidCallback>>[
              PopupMenuItem<VoidCallback>(
                value: () => ModerationSheets.showBlockedUsersSheet(context),
                child: const Text('Blocked users'),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: showSideColumn
            ? const Center(
                child: SizedBox(
                  width: _feedWidth + _sideWidth + AppSpacing.xl,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      SizedBox(width: _feedWidth, child: _Feed()),
                      SizedBox(width: AppSpacing.xl),
                      SizedBox(width: _sideWidth, child: CommunitySideColumn()),
                    ],
                  ),
                ),
              )
            : const Align(
                alignment: Alignment.topCenter,
                child: SizedBox(width: _feedWidth, child: _Feed()),
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showPostComposer(context),
        icon: const Icon(Icons.edit_outlined),
        label: const Text('New Post'),
      ),
    );
  }
}

class _Feed extends ConsumerWidget {
  const _Feed();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<CommunityPostEntity>> all = ref.watch(
      communityPostsProvider,
    );
    final List<CommunityPostEntity> posts = ref.watch(feedProvider);
    final bool isPhone = !AppFrameScope.hasSideNavigationOf(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(storiesProvider);
        await ref.read(communityPostsProvider.notifier).refresh();
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: <Widget>[
          const SliverToBoxAdapter(child: StoriesRow()),
          if (isPhone) const SliverToBoxAdapter(child: _CampusShortcuts()),
          const SliverToBoxAdapter(child: _FeedBar()),
          const SliverToBoxAdapter(child: SampleCampusBanner()),
          if (posts.isEmpty)
            SliverToBoxAdapter(
              child: all.hasError && !all.hasValue
                  ? UniSphereErrorState(
                      title: 'The feed did not load',
                      message: 'Check your connection and try again.',
                      onRetry: () => ref.invalidate(communityPostsProvider),
                    )
                  : all.hasValue
                  ? _EmptyFeed(hasPosts: all.value!.isNotEmpty)
                  : const Padding(
                      padding: EdgeInsets.all(AppSpacing.xxl),
                      child: Center(child: CircularProgressIndicator()),
                    ),
            )
          else
            SliverList.builder(
              itemCount: posts.length,
              itemBuilder: (_, int i) {
                final Widget tile = PostTile(
                  posts[i],
                  key: ValueKey<String>(posts[i].id),
                );
                // Edge to edge on phones, cards where there is room.
                return isPhone
                    ? Material(
                        color: scheme.surface,
                        shape: Border(
                          bottom: BorderSide(color: scheme.outline),
                        ),
                        child: tile,
                      )
                    : Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: Material(
                          color: scheme.surface,
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusLg,
                            ),
                            side: BorderSide(color: scheme.outline),
                          ),
                          child: tile,
                        ),
                      );
              },
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 96)),
        ],
      ),
    );
  }
}

/// Doors to the rest of campus on phones, where there is no side navigation.
class _CampusShortcuts extends StatelessWidget {
  const _CampusShortcuts();

  static const List<(String, IconData, String)> _items =
      <(String, IconData, String)>[
        ('Spaces', Icons.tag_rounded, AppRoutes.spaces),
        ('Bites', Icons.bolt_rounded, AppRoutes.bites),
        ('Events', Icons.event_rounded, AppRoutes.events),
        ('Skills', Icons.handshake_rounded, AppRoutes.skillExchange),
        ('Market', Icons.storefront_rounded, AppRoutes.marketplace),
      ];

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.xxs,
        AppSpacing.sm,
        AppSpacing.xs,
      ),
      child: Row(
        children: <Widget>[
          for (final (String label, IconData icon, String route) in _items)
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                onTap: () => context.push(route),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    children: <Widget>[
                      Icon(icon, size: 22, color: theme.colorScheme.primary),
                      const SizedBox(height: 4),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                        style: theme.textTheme.labelMedium,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// For you / Following / Saved on the left; order and topic on the right.
class _FeedBar extends ConsumerWidget {
  const _FeedBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FeedView view = ref.watch(feedViewProvider);
    final FeedViewNotifier feed = ref.read(feedViewProvider.notifier);
    final ThemeData theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.xs, 0, AppSpacing.xxs, 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  for (final FeedTab tab in FeedTab.values)
                    Semantics(
                      selected: view.tab == tab,
                      button: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => feed.showTab(tab),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 8,
                          ),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: view.tab == tab
                                  ? AppColors.marker
                                  : AppColors.marker.withValues(alpha: 0),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              tab.label,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: view.tab == tab
                                    ? AppColors.onMarker
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          PopupMenuButton<FeedSort>(
            tooltip: 'Sort posts',
            initialValue: view.sort,
            onSelected: feed.sortBy,
            itemBuilder: (_) => <PopupMenuEntry<FeedSort>>[
              for (final FeedSort s in FeedSort.values)
                PopupMenuItem<FeedSort>(value: s, child: Text(s.label)),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
              child: Row(
                children: <Widget>[
                  Text(view.sort.label, style: theme.textTheme.titleSmall),
                  const Icon(Icons.expand_more_rounded, size: 18),
                ],
              ),
            ),
          ),
          PopupMenuButton<int>(
            tooltip: 'Filter by topic',
            initialValue: view.category?.index ?? -1,
            onSelected: (int i) => feed.showCategory(
              i < 0 ? null : CommunityTopicCategory.values[i],
            ),
            itemBuilder: (_) => <PopupMenuEntry<int>>[
              const PopupMenuItem<int>(value: -1, child: Text('All topics')),
              for (final CommunityTopicCategory c
                  in CommunityTopicCategory.values)
                PopupMenuItem<int>(value: c.index, child: Text(c.label)),
            ],
            icon: Badge(
              isLabelVisible: view.category != null,
              smallSize: 9,
              child: const Icon(Icons.tune_rounded, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyFeed extends ConsumerWidget {
  const _EmptyFeed({required this.hasPosts});

  final bool hasPosts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FeedView view = ref.watch(feedViewProvider);
    if (view.category != null) {
      return UniSphereEmptyState(
        icon: Icons.filter_alt_off_outlined,
        title: 'Nothing about ${view.category!.shortLabel.toLowerCase()} here',
        description: 'Try another topic or clear the filter.',
        actionLabel: 'Show all topics',
        onAction: () => ref.read(feedViewProvider.notifier).showCategory(null),
      );
    }
    return switch (view.tab) {
      FeedTab.following when hasPosts => UniSphereEmptyState(
        icon: Icons.group_add_outlined,
        title: 'Follow people to fill this feed',
        description: 'Open someone\'s profile from a post and tap Follow.',
        actionLabel: 'Browse all posts',
        onAction: () =>
            ref.read(feedViewProvider.notifier).showTab(FeedTab.forYou),
      ),
      FeedTab.saved when hasPosts => const UniSphereEmptyState(
        icon: Icons.bookmark_border_rounded,
        title: 'No saved posts yet',
        description: 'Tap the bookmark on a post to keep it here.',
      ),
      _ => Column(
        children: <Widget>[
          UniSphereEmptyState(
            icon: Icons.forum_outlined,
            title: 'Start the first discussion',
            description:
                'Ask a question, share a study tip or run a quick poll.',
            actionLabel: 'Write a post',
            onAction: () => showPostComposer(context),
          ),
          const LoadSampleCampusButton(),
        ],
      ),
    };
  }
}
