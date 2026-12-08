import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/features/community/domain/community_repository.dart';
import 'package:unisphere/features/community/domain/entities/community_entities.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:uuid/uuid.dart';

/// Cloud-backed [CommunityRepository] persisting discussions, comments,
/// conversations, messages, blocks, and reports to Supabase PostgreSQL.
class SupabaseCommunityRepository implements CommunityRepository {
  SupabaseCommunityRepository({
    required this.client,
    required this.prefs,
    required this.activeUserId,
    required this.activeUserName,
  });

  static const Uuid _uuid = Uuid();

  final SupabaseClient client;
  final SharedPreferences prefs;

  @override
  final String activeUserId;

  @override
  final String activeUserName;

  DateTime? _lastSubmissionAt;

  @override
  bool get isCloudBacked => true;

  @override
  Future<List<CommunityPostEntity>> fetchPosts() async {
    try {
      final List<Map<String, dynamic>> rows = await client
          .from('community_posts')
          .select()
          .order('created_at', ascending: false)
          .limit(100);
      return rows
          .map(
            (Map<String, dynamic> r) =>
                CommunityPostEntity.fromJson(r, syncedOverride: true),
          )
          .toList();
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not load community discussions (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<CommunityPostEntity> createPost(CommunityPostEntity post) async {
    SpamProtectionGuard.validateText(
      '${post.title}\n${post.body}',
      lastSubmissionAt: _lastSubmissionAt,
    );
    try {
      final Map<String, dynamic> payload = post
          .copyWith(isSynced: true)
          .toJson()
        ..remove('is_synced')
        ..['author_id'] = activeUserId;

      final Map<String, dynamic> saved = await client
          .from('community_posts')
          .insert(payload)
          .select()
          .single();
      _lastSubmissionAt = DateTime.now();
      return CommunityPostEntity.fromJson(saved, syncedOverride: true);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not publish discussion (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<void> deletePost(String postId) async {
    await client
        .from('community_posts')
        .delete()
        .eq('id', postId)
        .eq('author_id', activeUserId);
  }

  @override
  Future<CommunityPostEntity> toggleLikePost(String postId) async {
    final Map<String, dynamic> row = await client
        .from('community_posts')
        .select()
        .eq('id', postId)
        .single();
    final CommunityPostEntity current = CommunityPostEntity.fromJson(
      row,
      syncedOverride: true,
    );
    final List<String> updatedLikes = List<String>.from(current.likedByUserIds);
    if (updatedLikes.contains(activeUserId)) {
      updatedLikes.remove(activeUserId);
    } else {
      updatedLikes.add(activeUserId);
    }
    final Map<String, dynamic> saved = await client
        .from('community_posts')
        .update(<String, dynamic>{'liked_by_user_ids': updatedLikes})
        .eq('id', postId)
        .select()
        .single();
    return CommunityPostEntity.fromJson(saved, syncedOverride: true);
  }

  @override
  Future<CommunityPostEntity> toggleSavePost(String postId) async {
    final Map<String, dynamic> row = await client
        .from('community_posts')
        .select()
        .eq('id', postId)
        .single();
    final CommunityPostEntity current = CommunityPostEntity.fromJson(
      row,
      syncedOverride: true,
    );
    final List<String> updatedSaved = List<String>.from(current.savedByUserIds);
    if (updatedSaved.contains(activeUserId)) {
      updatedSaved.remove(activeUserId);
    } else {
      updatedSaved.add(activeUserId);
    }
    final Map<String, dynamic> saved = await client
        .from('community_posts')
        .update(<String, dynamic>{'saved_by_user_ids': updatedSaved})
        .eq('id', postId)
        .select()
        .single();
    return CommunityPostEntity.fromJson(saved, syncedOverride: true);
  }

  @override
  Future<List<CommunityCommentEntity>> fetchComments(String postId) async {
    final List<Map<String, dynamic>> rows = await client
        .from('comments')
        .select()
        .eq('post_id', postId)
        .order('created_at', ascending: true);
    return rows.map(CommunityCommentEntity.fromJson).toList();
  }

  @override
  Future<CommunityCommentEntity> addComment(
    CommunityCommentEntity comment,
  ) async {
    SpamProtectionGuard.validateText(
      comment.body,
      lastSubmissionAt: _lastSubmissionAt,
      minCooldown: const Duration(seconds: 2),
    );
    final Map<String, dynamic> saved = await client
        .from('comments')
        .insert(comment.toJson()..['author_id'] = activeUserId)
        .select()
        .single();
    _lastSubmissionAt = DateTime.now();

    final List<CommunityCommentEntity> all = await fetchComments(
      comment.postId,
    );
    await client
        .from('community_posts')
        .update(<String, dynamic>{'comment_count': all.length})
        .eq('id', comment.postId);

    return CommunityCommentEntity.fromJson(saved);
  }

  @override
  Future<void> deleteComment({
    required String postId,
    required String commentId,
  }) async {
    await client
        .from('comments')
        .delete()
        .eq('id', commentId)
        .eq('author_id', activeUserId);
    final List<CommunityCommentEntity> remaining = await fetchComments(postId);
    await client
        .from('community_posts')
        .update(<String, dynamic>{'comment_count': remaining.length})
        .eq('id', postId);
  }

  @override
  Future<List<ConversationEntity>> fetchConversations() async {
    final List<Map<String, dynamic>> rows = await client
        .from('conversations')
        .select()
        .or(
          'participant_one_id.eq.$activeUserId,participant_two_id.eq.$activeUserId',
        )
        .order('updated_at', ascending: false);
    return rows.map(ConversationEntity.fromJson).toList();
  }

  @override
  Future<ConversationEntity> openOrCreateConversation({
    required String peerId,
    required String peerName,
    required ConversationContextType contextType,
    String? contextTitle,
  }) async {
    if (peerId == activeUserId) {
      throw const AppException(
        code: 'self_chat',
        message: 'You cannot start a conversation with yourself.',
      );
    }
    final List<ConversationEntity> existing = await fetchConversations();
    for (final ConversationEntity c in existing) {
      if (c.peerIdFor(activeUserId) == peerId &&
          c.contextType == contextType &&
          c.contextTitle == contextTitle) {
        return c;
      }
    }

    final ConversationEntity draft = ConversationEntity(
      id: _uuid.v4(),
      participantOneId: activeUserId,
      participantOneName: activeUserName,
      participantTwoId: peerId,
      participantTwoName: peerName,
      contextType: contextType,
      contextTitle: contextTitle,
      updatedAt: DateTime.now(),
    );

    final Map<String, dynamic> saved = await client
        .from('conversations')
        .insert(draft.toJson())
        .select()
        .single();
    return ConversationEntity.fromJson(saved);
  }

  @override
  Future<List<ChatMessageEntity>> fetchMessages(String conversationId) async {
    final List<Map<String, dynamic>> rows = await client
        .from('messages')
        .select()
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: true);
    return rows.map(ChatMessageEntity.fromJson).toList();
  }

  @override
  Future<ChatMessageEntity> sendMessage({
    required String conversationId,
    required String body,
  }) async {
    final String trimmed = body.trim();
    if (trimmed.isEmpty) {
      throw const AppException(
        code: 'empty_message',
        message: 'Message cannot be empty.',
      );
    }
    final ChatMessageEntity msg = ChatMessageEntity(
      id: _uuid.v4(),
      conversationId: conversationId,
      senderId: activeUserId,
      senderName: activeUserName,
      body: trimmed,
      createdAt: DateTime.now(),
    );

    final Map<String, dynamic> saved = await client
        .from('messages')
        .insert(msg.toJson())
        .select()
        .single();

    await client
        .from('conversations')
        .update(<String, dynamic>{
          'last_message_preview': trimmed,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', conversationId);

    return ChatMessageEntity.fromJson(saved);
  }

  @override
  Future<List<BlockedUserEntry>> fetchBlockedUsers() async {
    final List<Map<String, dynamic>> rows = await client
        .from('user_blocks')
        .select()
        .eq('blocker_id', activeUserId)
        .order('created_at', ascending: false);
    return rows.map(BlockedUserEntry.fromJson).toList();
  }

  @override
  Future<void> blockUser({
    required String blockedUserId,
    required String blockedUserName,
  }) async {
    if (blockedUserId == activeUserId) {
      return;
    }
    await client.from('user_blocks').upsert(<String, dynamic>{
      'blocker_id': activeUserId,
      'blocked_user_id': blockedUserId,
      'blocked_user_name': blockedUserName,
    }, onConflict: 'blocker_id,blocked_user_id');
  }

  @override
  Future<void> unblockUser(String blockedUserId) async {
    await client
        .from('user_blocks')
        .delete()
        .eq('blocker_id', activeUserId)
        .eq('blocked_user_id', blockedUserId);
  }

  @override
  Future<void> submitReport(ContentReportEntity report) async {
    await client
        .from('content_reports')
        .insert(report.toJson()..['reporter_id'] = activeUserId);
  }
}

/// Local-persistence [CommunityRepository] backed by [SharedPreferences].
class LocalCommunityRepository implements CommunityRepository {
  LocalCommunityRepository(this._prefs);

  static const Uuid _uuid = Uuid();
  static const String _postsKey = 'unisphere.local.community.posts';
  static const String _commentsKey = 'unisphere.local.community.comments';
  static const String _convKey = 'unisphere.local.social.conversations';
  static const String _messagesKey = 'unisphere.local.social.messages';
  static const String _blocksKey = 'unisphere.local.social.blocks';
  static const String _reportsKey = 'unisphere.local.social.reports';

  final SharedPreferences _prefs;
  DateTime? _lastSubmissionAt;

  @override
  bool get isCloudBacked => false;

  @override
  String get activeUserId => 'local';

  @override
  String get activeUserName => 'Local Student';

  @override
  Future<List<CommunityPostEntity>> fetchPosts() async {
    final List<CommunityPostEntity> list = _readList(
      _postsKey,
      (Map<String, dynamic> m) =>
          CommunityPostEntity.fromJson(m, syncedOverride: false),
    );
    list.sort(
      (CommunityPostEntity a, CommunityPostEntity b) =>
          b.createdAt.compareTo(a.createdAt),
    );
    return list;
  }

  @override
  Future<CommunityPostEntity> createPost(CommunityPostEntity post) async {
    SpamProtectionGuard.validateText(
      '${post.title}\n${post.body}',
      lastSubmissionAt: _lastSubmissionAt,
    );
    final CommunityPostEntity stored = post.copyWith(isSynced: false);
    final List<CommunityPostEntity> current = await fetchPosts();
    current.insert(0, stored);
    await _writeList(_postsKey, current.map((e) => e.toJson()).toList());
    _lastSubmissionAt = DateTime.now();
    return stored;
  }

  @override
  Future<void> deletePost(String postId) async {
    final List<CommunityPostEntity> current = await fetchPosts();
    current.removeWhere((CommunityPostEntity p) => p.id == postId);
    await _writeList(_postsKey, current.map((e) => e.toJson()).toList());

    final List<CommunityCommentEntity> comments = _readList(
      _commentsKey,
      CommunityCommentEntity.fromJson,
    );
    comments.removeWhere((CommunityCommentEntity c) => c.postId == postId);
    await _writeList(_commentsKey, comments.map((e) => e.toJson()).toList());
  }

  @override
  Future<CommunityPostEntity> toggleLikePost(String postId) async {
    final List<CommunityPostEntity> current = await fetchPosts();
    final int idx = current.indexWhere((p) => p.id == postId);
    if (idx < 0) {
      throw const AppException(message: 'Post not found.');
    }
    final List<String> likes = List<String>.from(current[idx].likedByUserIds);
    if (likes.contains(activeUserId)) {
      likes.remove(activeUserId);
    } else {
      likes.add(activeUserId);
    }
    current[idx] = current[idx].copyWith(likedByUserIds: likes);
    await _writeList(_postsKey, current.map((e) => e.toJson()).toList());
    return current[idx];
  }

  @override
  Future<CommunityPostEntity> toggleSavePost(String postId) async {
    final List<CommunityPostEntity> current = await fetchPosts();
    final int idx = current.indexWhere((p) => p.id == postId);
    if (idx < 0) {
      throw const AppException(message: 'Post not found.');
    }
    final List<String> saved = List<String>.from(current[idx].savedByUserIds);
    if (saved.contains(activeUserId)) {
      saved.remove(activeUserId);
    } else {
      saved.add(activeUserId);
    }
    current[idx] = current[idx].copyWith(savedByUserIds: saved);
    await _writeList(_postsKey, current.map((e) => e.toJson()).toList());
    return current[idx];
  }

  @override
  Future<List<CommunityCommentEntity>> fetchComments(String postId) async {
    final List<CommunityCommentEntity> all = _readList(
      _commentsKey,
      CommunityCommentEntity.fromJson,
    );
    final List<CommunityCommentEntity> filtered = all
        .where((CommunityCommentEntity c) => c.postId == postId)
        .toList();
    filtered.sort(
      (CommunityCommentEntity a, CommunityCommentEntity b) =>
          a.createdAt.compareTo(b.createdAt),
    );
    return filtered;
  }

  @override
  Future<CommunityCommentEntity> addComment(
    CommunityCommentEntity comment,
  ) async {
    SpamProtectionGuard.validateText(
      comment.body,
      lastSubmissionAt: _lastSubmissionAt,
      minCooldown: const Duration(milliseconds: 200),
    );
    final List<CommunityCommentEntity> all = _readList(
      _commentsKey,
      CommunityCommentEntity.fromJson,
    );
    all.add(comment);
    await _writeList(_commentsKey, all.map((e) => e.toJson()).toList());
    _lastSubmissionAt = DateTime.now();

    final int countForPost = all
        .where((CommunityCommentEntity c) => c.postId == comment.postId)
        .length;
    await _updatePostCommentCount(comment.postId, countForPost);
    return comment;
  }

  @override
  Future<void> deleteComment({
    required String postId,
    required String commentId,
  }) async {
    final List<CommunityCommentEntity> all = _readList(
      _commentsKey,
      CommunityCommentEntity.fromJson,
    );
    all.removeWhere((CommunityCommentEntity c) => c.id == commentId);
    await _writeList(_commentsKey, all.map((e) => e.toJson()).toList());

    final int countForPost = all
        .where((CommunityCommentEntity c) => c.postId == postId)
        .length;
    await _updatePostCommentCount(postId, countForPost);
  }

  Future<void> _updatePostCommentCount(String postId, int count) async {
    final List<CommunityPostEntity> posts = await fetchPosts();
    final int idx = posts.indexWhere((p) => p.id == postId);
    if (idx >= 0) {
      posts[idx] = posts[idx].copyWith(commentCount: count);
      await _writeList(_postsKey, posts.map((e) => e.toJson()).toList());
    }
  }

  @override
  Future<List<ConversationEntity>> fetchConversations() async {
    final List<ConversationEntity> list = _readList(
      _convKey,
      ConversationEntity.fromJson,
    );
    list.sort(
      (ConversationEntity a, ConversationEntity b) =>
          b.updatedAt.compareTo(a.updatedAt),
    );
    return list;
  }

  @override
  Future<ConversationEntity> openOrCreateConversation({
    required String peerId,
    required String peerName,
    required ConversationContextType contextType,
    String? contextTitle,
  }) async {
    if (peerId == activeUserId) {
      throw const AppException(
        code: 'self_chat',
        message: 'You cannot start a conversation with yourself.',
      );
    }
    final List<ConversationEntity> existing = await fetchConversations();
    for (final ConversationEntity c in existing) {
      if (c.peerIdFor(activeUserId) == peerId &&
          c.contextType == contextType &&
          c.contextTitle == contextTitle) {
        return c;
      }
    }

    final ConversationEntity created = ConversationEntity(
      id: _uuid.v4(),
      participantOneId: activeUserId,
      participantOneName: activeUserName,
      participantTwoId: peerId,
      participantTwoName: peerName,
      contextType: contextType,
      contextTitle: contextTitle,
      updatedAt: DateTime.now(),
    );
    existing.insert(0, created);
    await _writeList(_convKey, existing.map((e) => e.toJson()).toList());
    return created;
  }

  @override
  Future<List<ChatMessageEntity>> fetchMessages(String conversationId) async {
    final List<ChatMessageEntity> all = _readList(
      _messagesKey,
      ChatMessageEntity.fromJson,
    );
    return all
        .where((ChatMessageEntity m) => m.conversationId == conversationId)
        .toList()
      ..sort(
        (ChatMessageEntity a, ChatMessageEntity b) =>
            a.createdAt.compareTo(b.createdAt),
      );
  }

  @override
  Future<ChatMessageEntity> sendMessage({
    required String conversationId,
    required String body,
  }) async {
    final String trimmed = body.trim();
    if (trimmed.isEmpty) {
      throw const AppException(
        code: 'empty_message',
        message: 'Message cannot be empty.',
      );
    }
    final ChatMessageEntity msg = ChatMessageEntity(
      id: _uuid.v4(),
      conversationId: conversationId,
      senderId: activeUserId,
      senderName: activeUserName,
      body: trimmed,
      createdAt: DateTime.now(),
    );
    final List<ChatMessageEntity> all = _readList(
      _messagesKey,
      ChatMessageEntity.fromJson,
    );
    all.add(msg);
    await _writeList(_messagesKey, all.map((e) => e.toJson()).toList());

    final List<ConversationEntity> convs = await fetchConversations();
    final int idx = convs.indexWhere((c) => c.id == conversationId);
    if (idx >= 0) {
      convs[idx] = convs[idx].copyWith(
        lastMessagePreview: trimmed,
        updatedAt: DateTime.now(),
      );
      await _writeList(_convKey, convs.map((e) => e.toJson()).toList());
    }
    return msg;
  }

  @override
  Future<List<BlockedUserEntry>> fetchBlockedUsers() async {
    return _readList(_blocksKey, BlockedUserEntry.fromJson);
  }

  @override
  Future<void> blockUser({
    required String blockedUserId,
    required String blockedUserName,
  }) async {
    if (blockedUserId == activeUserId) {
      return;
    }
    final List<BlockedUserEntry> current = await fetchBlockedUsers();
    if (current.any((b) => b.blockedUserId == blockedUserId)) {
      return;
    }
    current.insert(
      0,
      BlockedUserEntry(
        blockedUserId: blockedUserId,
        blockedUserName: blockedUserName,
        blockedAt: DateTime.now(),
      ),
    );
    await _writeList(_blocksKey, current.map((e) => e.toJson()).toList());
  }

  @override
  Future<void> unblockUser(String blockedUserId) async {
    final List<BlockedUserEntry> current = await fetchBlockedUsers();
    current.removeWhere((b) => b.blockedUserId == blockedUserId);
    await _writeList(_blocksKey, current.map((e) => e.toJson()).toList());
  }

  @override
  Future<void> submitReport(ContentReportEntity report) async {
    final List<Map<String, dynamic>> current = _readList(
      _reportsKey,
      (Map<String, dynamic> m) => m,
    );
    current.add(report.toJson());
    await _writeList(_reportsKey, current);
  }

  List<T> _readList<T>(
    String key,
    T Function(Map<String, dynamic> map) parser,
  ) {
    final String? raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) {
      return <T>[];
    }
    final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((dynamic item) => parser(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> _writeList(
    String key,
    List<Map<String, dynamic>> items,
  ) async {
    await _prefs.setString(key, jsonEncode(items));
  }
}
