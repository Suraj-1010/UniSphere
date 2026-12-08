import 'package:flutter/material.dart';

import 'package:unisphere/core/errors/app_exception.dart';

enum CommunityTopicCategory {
  questions('questions', 'Ask Questions', Icons.help_outline_rounded),
  knowledge('knowledge', 'Share Knowledge', Icons.lightbulb_outline_rounded),
  studyGroups('study_groups', 'Study Groups', Icons.groups_outlined),
  campusLife('campus_life', 'Campus Life', Icons.apartment_rounded),
  careers('careers', 'Internships & Careers', Icons.work_outline_rounded);

  const CommunityTopicCategory(this.dbValue, this.label, this.icon);

  final String dbValue;
  final String label;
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

/// Student discussion post mapped to `public.community_posts`.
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
    this.likedByUserIds = const <String>[],
    this.savedByUserIds = const <String>[],
    this.commentCount = 0,
    this.isSynced = false,
  });

  final String id;
  final String authorId;
  final String authorName;
  final String? authorUniversity;
  final CommunityTopicCategory category;
  final String title;
  final String body;
  final List<String> likedByUserIds;
  final List<String> savedByUserIds;
  final int commentCount;
  final DateTime createdAt;
  final bool isSynced;

  bool isLikedBy(String userId) => likedByUserIds.contains(userId);
  bool isSavedBy(String userId) => savedByUserIds.contains(userId);
  int get likeCount => likedByUserIds.length;

  CommunityPostEntity copyWith({
    List<String>? likedByUserIds,
    List<String>? savedByUserIds,
    int? commentCount,
    bool? isSynced,
  }) {
    return CommunityPostEntity(
      id: id,
      authorId: authorId,
      authorName: authorName,
      authorUniversity: authorUniversity,
      category: category,
      title: title,
      body: body,
      likedByUserIds: likedByUserIds ?? this.likedByUserIds,
      savedByUserIds: savedByUserIds ?? this.savedByUserIds,
      commentCount: commentCount ?? this.commentCount,
      createdAt: createdAt,
      isSynced: isSynced ?? this.isSynced,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'author_id': authorId,
        'author_name': authorName,
        'author_university': authorUniversity,
        'category': category.dbValue,
        'title': title.trim(),
        'body': body.trim(),
        'liked_by_user_ids': likedByUserIds,
        'saved_by_user_ids': savedByUserIds,
        'comment_count': commentCount,
        'created_at': createdAt.toUtc().toIso8601String(),
        'is_synced': isSynced,
      };

  factory CommunityPostEntity.fromJson(
    Map<String, dynamic> json, {
    bool? syncedOverride,
  }) {
    final List<dynamic> rawLikes =
        (json['liked_by_user_ids'] as List<dynamic>?) ?? const <dynamic>[];
    final List<dynamic> rawSaved =
        (json['saved_by_user_ids'] as List<dynamic>?) ?? const <dynamic>[];
    return CommunityPostEntity(
      id: json['id'] as String,
      authorId: json['author_id'] as String,
      authorName: (json['author_name'] as String?) ?? 'Student',
      authorUniversity: json['author_university'] as String?,
      category: CommunityTopicCategory.fromDb(
        (json['category'] as String?) ?? 'questions',
      ),
      title: (json['title'] as String?) ?? '',
      body: (json['body'] as String?) ?? '',
      likedByUserIds: rawLikes.map((dynamic e) => e.toString()).toList(),
      savedByUserIds: rawSaved.map((dynamic e) => e.toString()).toList(),
      commentCount: (json['comment_count'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      isSynced: syncedOverride ?? ((json['is_synced'] as bool?) ?? false),
    );
  }
}

/// Discussion comment mapped to `public.comments`.
class CommunityCommentEntity {
  const CommunityCommentEntity({
    required this.id,
    required this.postId,
    required this.authorId,
    required this.authorName,
    required this.body,
    required this.createdAt,
  });

  final String id;
  final String postId;
  final String authorId;
  final String authorName;
  final String body;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'post_id': postId,
        'author_id': authorId,
        'author_name': authorName,
        'body': body.trim(),
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  factory CommunityCommentEntity.fromJson(Map<String, dynamic> json) {
    return CommunityCommentEntity(
      id: json['id'] as String,
      postId: json['post_id'] as String,
      authorId: json['author_id'] as String,
      authorName: (json['author_name'] as String?) ?? 'Student',
      body: (json['body'] as String?) ?? '',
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
