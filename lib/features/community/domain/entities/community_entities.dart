import 'package:flutter/material.dart';

import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/core/utils/json_maps.dart';
import 'package:unisphere/shared/models/social_models.dart';

enum CommunityTopicCategory {
  questions(
    'questions',
    'Ask Questions',
    'Question',
    Icons.help_outline_rounded,
  ),
  knowledge(
    'knowledge',
    'Share Knowledge',
    'Knowledge',
    Icons.lightbulb_outline_rounded,
  ),
  studyGroups('study_groups', 'Study Groups', 'Study group', Icons.groups_outlined),
  campusLife('campus_life', 'Campus Life', 'Campus life', Icons.apartment_rounded),
  careers('careers', 'Internships & Careers', 'Careers', Icons.work_outline_rounded);

  const CommunityTopicCategory(
    this.dbValue,
    this.label,
    this.shortLabel,
    this.icon,
  );

  final String dbValue;
  final String label;

  /// Fits a chip or a post's byline.
  final String shortLabel;
  final IconData icon;

  static CommunityTopicCategory fromDb(String raw) {
    for (final CommunityTopicCategory c in CommunityTopicCategory.values) {
      if (c.dbValue == raw) {
        return c;
      }
    }
    return CommunityTopicCategory.questions;
  }
}

/// One-tap reactions on a post. Each person has at most one per post.
enum PostReaction {
  like('like', '👍', 'Like'),
  love('love', '❤️', 'Love'),
  haha('haha', '😂', 'Haha'),
  wow('wow', '😮', 'Wow'),
  insightful('insightful', '💡', 'Insightful');

  const PostReaction(this.dbValue, this.emoji, this.label);

  final String dbValue;
  final String emoji;
  final String label;

  static PostReaction? fromDb(String? raw) {
    for (final PostReaction r in PostReaction.values) {
      if (r.dbValue == raw) {
        return r;
      }
    }
    return null;
  }
}

/// Community post mapped to `public.community_posts`: text, photos, a poll,
/// or a repost of another post.
class CommunityPostEntity {
  const CommunityPostEntity({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.category,
    required this.title,
    required this.body,
    required this.createdAt,
    this.authorUniversity,
    this.authorRole = CampusRole.student,
    this.reactions = const <String, String>{},
    this.savedByUserIds = const <String>[],
    this.photoUrls = const <String>[],
    this.tags = const <String>[],
    this.pollOptions = const <String>[],
    this.pollVotes = const <String, int>{},
    this.repostOfId,
    this.isRepost = false,
    this.acceptedCommentId,
    this.commentCount = 0,
    this.isSynced = false,
  });

  final String id;
  final String authorId;
  final String authorName;
  final String? authorUniversity;
  final CampusRole authorRole;
  final CommunityTopicCategory category;

  /// Optional headline; empty for short posts.
  final String title;
  final String body;

  /// [PostReaction.dbValue] by user id.
  final Map<String, String> reactions;
  final List<String> savedByUserIds;
  final List<String> photoUrls;

  /// Lower-case hashtags without the `#`.
  final List<String> tags;
  final List<String> pollOptions;

  /// Chosen option index by user id.
  final Map<String, int> pollVotes;

  /// Null on a repost means the original was deleted.
  final String? repostOfId;
  final bool isRepost;

  /// Best answer picked by the asker.
  final String? acceptedCommentId;
  final int commentCount;
  final DateTime createdAt;
  final bool isSynced;

  bool isLikedBy(String userId) => reactions.containsKey(userId);
  bool isSavedBy(String userId) => savedByUserIds.contains(userId);
  int get likeCount => reactions.length;
  bool get hasPoll => pollOptions.length >= 2;
  bool get isQuestion => category == CommunityTopicCategory.questions;

  /// A repost with nothing added.
  bool get isPlainRepost => isRepost && title.isEmpty && body.isEmpty;

  /// What to call this post in share sheets, notifications and reports.
  String get headline {
    if (title.trim().isNotEmpty) {
      return title.trim();
    }
    if (body.trim().isNotEmpty) {
      return body.trim();
    }
    return isRepost ? 'Repost by $authorName' : 'Photo by $authorName';
  }

  PostReaction? reactionOf(String userId) =>
      PostReaction.fromDb(reactions[userId]);

  /// The most used reactions, best first, for the compact summary.
  List<PostReaction> get topReactions {
    final Map<PostReaction, int> counts = <PostReaction, int>{};
    for (final String raw in reactions.values) {
      final PostReaction? r = PostReaction.fromDb(raw);
      if (r != null) {
        counts[r] = (counts[r] ?? 0) + 1;
      }
    }
    final List<PostReaction> sorted = counts.keys.toList()
      ..sort((PostReaction a, PostReaction b) => counts[b]! - counts[a]!);
    return sorted.take(3).toList();
  }

  int votesFor(int option) =>
      pollVotes.values.where((int v) => v == option).length;

  CommunityPostEntity withReaction(String userId, PostReaction? reaction) {
    final Map<String, String> next = Map<String, String>.of(reactions)
      ..remove(userId);
    if (reaction != null) {
      next[userId] = reaction.dbValue;
    }
    return copyWith(reactions: next);
  }

  CommunityPostEntity withSaveToggled(String userId) => copyWith(
        savedByUserIds: isSavedBy(userId)
            ? savedByUserIds.where((String id) => id != userId).toList()
            : <String>[...savedByUserIds, userId],
      );

  CommunityPostEntity withVote(String userId, int option) {
    if (option < 0 || option >= pollOptions.length) {
      return this;
    }
    return copyWith(pollVotes: <String, int>{...pollVotes, userId: option});
  }

  CommunityPostEntity copyWith({
    Map<String, String>? reactions,
    List<String>? savedByUserIds,
    Map<String, int>? pollVotes,
    String? acceptedCommentId,
    bool clearAcceptedComment = false,
    int? commentCount,
    bool? isSynced,
  }) {
    return CommunityPostEntity(
      id: id,
      authorId: authorId,
      authorName: authorName,
      authorUniversity: authorUniversity,
      authorRole: authorRole,
      category: category,
      title: title,
      body: body,
      reactions: reactions ?? this.reactions,
      savedByUserIds: savedByUserIds ?? this.savedByUserIds,
      photoUrls: photoUrls,
      tags: tags,
      pollOptions: pollOptions,
      pollVotes: pollVotes ?? this.pollVotes,
      repostOfId: repostOfId,
      isRepost: isRepost,
      acceptedCommentId: clearAcceptedComment
          ? null
          : (acceptedCommentId ?? this.acceptedCommentId),
      commentCount: commentCount ?? this.commentCount,
      createdAt: createdAt,
      isSynced: isSynced ?? this.isSynced,
    );
  }

  /// The columns a client may write when publishing. Everything else is owned
  /// by the server.
  Map<String, dynamic> toInsertJson() => <String, dynamic>{
        'id': id,
        'author_id': authorId,
        'author_name': authorName,
        'author_university': authorUniversity,
        'author_role': authorRole.dbValue,
        'category': category.dbValue,
        'title': title.trim(),
        'body': body.trim(),
        'photo_urls': photoUrls,
        'tags': tags,
        'poll_options': pollOptions,
        'repost_of_id': repostOfId,
        'is_repost': isRepost,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  Map<String, dynamic> toJson() => <String, dynamic>{
        ...toInsertJson(),
        'reactions': reactions,
        'saved_by_user_ids': savedByUserIds,
        'poll_votes': pollVotes,
        'accepted_comment_id': acceptedCommentId,
        'comment_count': commentCount,
        'is_synced': isSynced,
      };

  factory CommunityPostEntity.fromJson(
    Map<String, dynamic> json, {
    bool? syncedOverride,
  }) {
    // Posts saved by 1.0 only have `liked_by_user_ids`.
    final Map<String, String> reactions = <String, String>{
      if (json['reactions'] == null)
        for (final String id in JsonMaps.list(json['liked_by_user_ids']))
          id: PostReaction.like.dbValue,
      ...JsonMaps.strings(json['reactions']),
    };
    return CommunityPostEntity(
      id: json['id'] as String,
      authorId: json['author_id'] as String,
      authorName: (json['author_name'] as String?) ?? 'Student',
      authorUniversity: json['author_university'] as String?,
      authorRole: CampusRole.fromDb(json['author_role'] as String?),
      category: CommunityTopicCategory.fromDb(
        (json['category'] as String?) ?? 'questions',
      ),
      title: (json['title'] as String?) ?? '',
      body: (json['body'] as String?) ?? '',
      reactions: reactions,
      savedByUserIds: JsonMaps.list(json['saved_by_user_ids']),
      photoUrls: JsonMaps.list(json['photo_urls']),
      tags: JsonMaps.list(json['tags']),
      pollOptions: JsonMaps.list(json['poll_options']),
      pollVotes: JsonMaps.ints(json['poll_votes']),
      repostOfId: json['repost_of_id'] as String?,
      isRepost: (json['is_repost'] as bool?) ?? false,
      acceptedCommentId: json['accepted_comment_id'] as String?,
      commentCount: (json['comment_count'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      isSynced: syncedOverride ?? ((json['is_synced'] as bool?) ?? false),
    );
  }
}

/// Comment mapped to `public.comments`. [parentId] makes it a reply.
class CommunityCommentEntity {
  const CommunityCommentEntity({
    required this.id,
    required this.postId,
    required this.authorId,
    required this.authorName,
    required this.body,
    required this.createdAt,
    this.authorRole = CampusRole.student,
    this.parentId,
    this.votes = const <String, int>{},
  });

  final String id;
  final String postId;
  final String? parentId;
  final String authorId;
  final String authorName;
  final CampusRole authorRole;
  final String body;

  /// +1 or -1 by user id.
  final Map<String, int> votes;
  final DateTime createdAt;

  int get score => votes.values.fold(0, (int sum, int v) => sum + v);
  int voteOf(String userId) => votes[userId] ?? 0;

  CommunityCommentEntity copyWith({Map<String, int>? votes}) {
    return CommunityCommentEntity(
      id: id,
      postId: postId,
      parentId: parentId,
      authorId: authorId,
      authorName: authorName,
      authorRole: authorRole,
      body: body,
      votes: votes ?? this.votes,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toInsertJson() => <String, dynamic>{
        'id': id,
        'post_id': postId,
        'parent_id': parentId,
        'author_id': authorId,
        'author_name': authorName,
        'author_role': authorRole.dbValue,
        'body': body.trim(),
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  Map<String, dynamic> toJson() => <String, dynamic>{
        ...toInsertJson(),
        'votes': votes,
      };

  factory CommunityCommentEntity.fromJson(Map<String, dynamic> json) {
    return CommunityCommentEntity(
      id: json['id'] as String,
      postId: json['post_id'] as String,
      parentId: json['parent_id'] as String?,
      authorId: json['author_id'] as String,
      authorName: (json['author_name'] as String?) ?? 'Student',
      authorRole: CampusRole.fromDb(json['author_role'] as String?),
      body: (json['body'] as String?) ?? '',
      votes: JsonMaps.ints(json['votes']),
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    );
  }
}

/// Basic spam and abuse guard for community posts and comments.
abstract final class SpamProtectionGuard {
  static final RegExp _urlRegex = RegExp(r'https?://', caseSensitive: false);
  static final RegExp _repeatedCharRegex = RegExp(r'(.)\1{14,}');

  static void validateText(
    String text, {
    DateTime? lastSubmissionAt,
    DateTime? now,
    Duration minCooldown = const Duration(seconds: 4),
  }) {
    final DateTime current = now ?? DateTime.now();
    if (lastSubmissionAt != null &&
        current.difference(lastSubmissionAt) < minCooldown) {
      throw const AppException(
        code: 'rate_limited',
        message: 'Please wait a few seconds before posting again.',
      );
    }

    final String trimmed = text.trim();
    if (trimmed.length < 3) {
      throw const AppException(
        code: 'too_short',
        message: 'Content must be at least 3 characters long.',
      );
    }

    if (_urlRegex.allMatches(trimmed).length >= 4) {
      throw const AppException(
        code: 'spam_links',
        message: 'Too many external links detected. Please keep posts helpful.',
      );
    }

    if (_repeatedCharRegex.hasMatch(trimmed)) {
      throw const AppException(
        code: 'spam_characters',
        message: 'Excessive repeated characters detected.',
      );
    }
  }
}
