import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unisphere/features/community/domain/entities/community_entities.dart';
import 'package:unisphere/features/community/domain/feed_ranking.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/social/presentation/providers/social_providers.dart';

enum FeedTab {
  forYou('For you'),
  following('Following'),
  saved('Saved');

  const FeedTab(this.label);
  final String label;
}

/// What the feed is showing.
class FeedView {
  const FeedView({
    this.tab = FeedTab.forYou,
    this.sort = FeedSort.hot,
    this.category,
  });

  final FeedTab tab;
  final FeedSort sort;
  final CommunityTopicCategory? category;
}

class FeedViewNotifier extends Notifier<FeedView> {
  @override
  FeedView build() => const FeedView();

  void showTab(FeedTab tab) => state = FeedView(
        tab: tab,
        sort: state.sort,
        category: state.category,
      );

  void sortBy(FeedSort sort) => state = FeedView(
        tab: state.tab,
        sort: sort,
        category: state.category,
      );

  /// Null shows every topic.
  void showCategory(CommunityTopicCategory? category) => state = FeedView(
        tab: state.tab,
        sort: state.sort,
        category: category,
      );
}

final NotifierProvider<FeedViewNotifier, FeedView> feedViewProvider =
    NotifierProvider<FeedViewNotifier, FeedView>(FeedViewNotifier.new);

/// Posts for the current [FeedView], in order.
final Provider<List<CommunityPostEntity>> feedProvider =
    Provider<List<CommunityPostEntity>>((Ref ref) {
      final FeedView view = ref.watch(feedViewProvider);
      final String me = ref.watch(communityRepositoryProvider).activeUserId;
      final Set<String> following = view.tab == FeedTab.following
          ? ref.watch(followingProvider).value ?? const <String>{}
          : const <String>{};
      final List<CommunityPostEntity> posts =
          ref.watch(communityPostsProvider).value ??
          const <CommunityPostEntity>[];
      return FeedRanking.sort(
        posts.where(
          (CommunityPostEntity p) =>
              (view.category == null || p.category == view.category) &&
              switch (view.tab) {
                FeedTab.forYou => true,
                FeedTab.following =>
                  p.authorId == me || following.contains(p.authorId),
                FeedTab.saved => p.isSavedBy(me),
              },
        ),
        view.sort,
      );
    });

final Provider<List<MapEntry<String, int>>> trendingTagsProvider =
    Provider<List<MapEntry<String, int>>>((Ref ref) {
      return FeedRanking.trending(
        ref.watch(communityPostsProvider).value ??
            const <CommunityPostEntity>[],
      );
    });
