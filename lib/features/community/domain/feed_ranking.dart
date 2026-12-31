import 'dart:math' as math;

import 'package:unisphere/features/community/domain/entities/community_entities.dart';

enum FeedSort {
  hot('Hot'),
  newest('New'),
  top('Top');

  const FeedSort(this.label);
  final String label;
}

/// A comment placed in its thread, ready to render in order.
class ThreadedComment {
  const ThreadedComment(this.comment, this.depth);

  final CommunityCommentEntity comment;
  final int depth;
}

/// Pure ranking rules for the feed, hashtags and comment threads.
abstract final class FeedRanking {
  static final RegExp _tagRegex = RegExp(
    r'(?<![\w&/])#([\p{L}\p{N}_]{2,40})',
    unicode: true,
  );

  /// Unique lower-case hashtags in [text], in order, at most ten.
  static List<String> extractTags(String text) {
    return _tagRegex
        .allMatches(text)
        .map((RegExpMatch m) => m.group(1)!.toLowerCase())
        .toSet()
        .take(10)
        .toList();
  }

  static int engagement(CommunityPostEntity p) =>
      p.likeCount + p.commentCount * 2 + p.savedByUserIds.length;

  /// Engagement on a log scale plus freshness: a post needs about ten times
  /// the engagement to outrank one published 12 hours later.
  static double hotScore(CommunityPostEntity p) {
    final double ageHours =
        p.createdAt.millisecondsSinceEpoch / Duration.millisecondsPerHour;
    return math.log(engagement(p) + 1) / math.ln10 + ageHours / 12;
  }

  static List<CommunityPostEntity> sort(
    Iterable<CommunityPostEntity> posts,
    FeedSort by,
  ) {
    final List<CommunityPostEntity> out = posts.toList();
    int newest(CommunityPostEntity a, CommunityPostEntity b) =>
        b.createdAt.compareTo(a.createdAt);
    switch (by) {
      case FeedSort.newest:
        out.sort(newest);
      case FeedSort.top:
        out.sort((CommunityPostEntity a, CommunityPostEntity b) {
          final int diff = engagement(b) - engagement(a);
          return diff != 0 ? diff : newest(a, b);
        });
      case FeedSort.hot:
        out.sort(
          (CommunityPostEntity a, CommunityPostEntity b) =>
              hotScore(b).compareTo(hotScore(a)),
        );
    }
    return out;
  }

  /// Hashtags used in the last week, most used first.
  static List<MapEntry<String, int>> trending(
    Iterable<CommunityPostEntity> posts, {
    DateTime? now,
    int limit = 5,
  }) {
    final DateTime since = (now ?? DateTime.now()).subtract(
      const Duration(days: 7),
    );
    final Map<String, int> counts = <String, int>{};
    for (final CommunityPostEntity p in posts) {
      if (p.createdAt.isBefore(since)) {
        continue;
      }
      for (final String tag in p.tags) {
        counts[tag] = (counts[tag] ?? 0) + 1;
      }
    }
    final List<MapEntry<String, int>> sorted = counts.entries.toList()
      ..sort((MapEntry<String, int> a, MapEntry<String, int> b) {
        final int diff = b.value - a.value;
        return diff != 0 ? diff : a.key.compareTo(b.key);
      });
    return sorted.take(limit).toList();
  }

  /// Orders comments as threads: the accepted answer first, then by score,
  /// then oldest first. Replies whose parent is hidden are shown at the top
  /// level so nothing disappears.
  static List<ThreadedComment> thread(
    List<CommunityCommentEntity> comments, {
    String? acceptedId,
  }) {
    final Set<String> ids = comments
        .map((CommunityCommentEntity c) => c.id)
        .toSet();
    final Map<String?, List<CommunityCommentEntity>> children =
        <String?, List<CommunityCommentEntity>>{};
    for (final CommunityCommentEntity c in comments) {
      final String? parent = ids.contains(c.parentId) ? c.parentId : null;
      (children[parent] ??= <CommunityCommentEntity>[]).add(c);
    }
    final List<ThreadedComment> out = <ThreadedComment>[];
    final Set<String> visited = <String>{};
    void walk(String? parent, int depth) {
      final List<CommunityCommentEntity> level =
          children[parent] ?? <CommunityCommentEntity>[];
      level.sort((CommunityCommentEntity a, CommunityCommentEntity b) {
        if (a.id == acceptedId || b.id == acceptedId) {
          return a.id == acceptedId ? -1 : 1;
        }
        final int diff = b.score - a.score;
        return diff != 0 ? diff : a.createdAt.compareTo(b.createdAt);
      });
      for (final CommunityCommentEntity c in level) {
        if (visited.add(c.id)) {
          out.add(ThreadedComment(c, depth));
          walk(c.id, depth + 1);
        }
      }
    }

    walk(null, 0);
    return out;
  }
}
