import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/core/utils/local_json_store.dart';
import 'package:unisphere/features/community/domain/community_repository.dart';
import 'package:unisphere/features/community/domain/entities/community_entities.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:uuid/uuid.dart';

/// Cloud-backed [CommunityRepository] persisting discussions, comments,
/// conversations, messages, directory queries, blocks, and reports to Supabase.
class SupabaseCommunityRepository implements CommunityRepository {
  SupabaseCommunityRepository({
    required this.client,
    required this.prefs,
    required this.activeUserId,
    required this.activeUserName,
    this.activeUserRole = CampusRole.student,
    this.activeUserStudentId,
    this.activeUserDepartment,
  });

  static const Uuid _uuid = Uuid();

  final SupabaseClient client;
  final SharedPreferences prefs;

  @override
  final String activeUserId;

  @override
  final String activeUserName;

  @override
  final CampusRole activeUserRole;

  @override
  final String? activeUserStudentId;

  @override
  final String? activeUserDepartment;

  DateTime? _lastSubmissionAt;

  @override
  bool get isCloudBacked => true;

  @override
  Future<List<CampusDirectoryMember>> fetchCampusDirectory() async {
    try {
      final List<Map<String, dynamic>> rows = await client
          .from('student_directory')
          .select()
          .neq('user_id', activeUserId)
          .order('display_name', ascending: true)
          .limit(100);
      return rows.map(CampusDirectoryMember.fromJson).toList();
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not load campus directory (${e.message}).',
        cause: e,
      );
    }
  }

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
  Future<CommunityPostEntity?> fetchPost(String postId) async {
    if (!Uuid.isValidUUID(fromString: postId)) {
      return null;
    }
    final Map<String, dynamic>? row = await client
        .from('community_posts')
        .select()
        .eq('id', postId)
        .maybeSingle();
    return row == null
        ? null
        : CommunityPostEntity.fromJson(row, syncedOverride: true);
  }

  @override
  Future<CommunityPostEntity> createPost(CommunityPostEntity post) async {
    _checkPost(post, _lastSubmissionAt);
    try {
      final Map<String, dynamic> saved = await client
          .from('community_posts')
          .insert(post.toInsertJson()..['author_id'] = activeUserId)
          .select()
          .single();
      _lastSubmissionAt = DateTime.now();
      return CommunityPostEntity.fromJson(saved, syncedOverride: true);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not publish your post (${e.message}).',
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

  /// Runs a function that changes only my own entry on a post.
  Future<CommunityPostEntity> _postRpc(
    String name,
    Map<String, dynamic> params,
  ) async {
    try {
      final Map<String, dynamic> row = await client
          .rpc<List<Map<String, dynamic>>>(name, params: params)
          .single();
      return CommunityPostEntity.fromJson(row, syncedOverride: true);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not update this post (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<CommunityPostEntity> reactToPost(
    String postId,
    PostReaction? reaction,
  ) {
    return _postRpc('react_to_post', <String, dynamic>{
      'p_post_id': postId,
      'p_reaction': reaction?.dbValue,
    });
  }

  @override
  Future<CommunityPostEntity> toggleSavePost(String postId) {
    return _postRpc('toggle_save_post', <String, dynamic>{
      'p_post_id': postId,
    });
  }

  @override
  Future<CommunityPostEntity> voteOnPoll(String postId, int optionIndex) {
    return _postRpc('vote_on_poll', <String, dynamic>{
      'p_post_id': postId,
      'p_option': optionIndex,
    });
  }

  @override
  Future<void> acceptAnswer(String postId, String? commentId) async {
    await client
        .from('community_posts')
        .update(<String, dynamic>{'accepted_comment_id': commentId})
        .eq('id', postId)
        .eq('author_id', activeUserId);
  }

  @override
  Future<String> uploadPhoto(
    Uint8List bytes, {
    String extension = 'jpg',
  }) async {
    final String path = '$activeUserId/${_uuid.v4()}.$extension';
    try {
      await client.storage.from('social').uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              contentType: extension == 'png' ? 'image/png' : 'image/jpeg',
            ),
          );
    } on StorageException catch (e) {
      throw AppException(
        message: 'Could not upload the photo (${e.message}).',
        cause: e,
      );
    }
    return client.storage.from('social').getPublicUrl(path);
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
        .insert(comment.toInsertJson()..['author_id'] = activeUserId)
        .select()
        .single();
    _lastSubmissionAt = DateTime.now();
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
  }

  @override
  Future<void> voteOnComment(String commentId, int vote) async {
    await client.rpc<void>('vote_on_comment', params: <String, dynamic>{
      'p_comment_id': commentId,
      'p_vote': vote,
    });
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
    CampusRole peerRole = CampusRole.student,
    String? peerStudentId,
    String? peerDepartment,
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
      participantOneRole: activeUserRole,
      participantOneStudentId: activeUserRole.isStudent
          ? activeUserStudentId
          : null,
      participantOneDepartment: activeUserRole.isStudent
          ? activeUserDepartment
          : null,
      participantTwoId: peerId,
      participantTwoName: peerName.trim(),
      participantTwoRole: peerRole,
      participantTwoStudentId: peerRole.isStudent ? peerStudentId : null,
      participantTwoDepartment: peerRole.isStudent ? peerDepartment : null,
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
    String? replyToId,
    String? imageUrl,
    String? sharedPostId,
  }) async {
    _checkMessage(body, imageUrl: imageUrl, sharedPostId: sharedPostId);
    final ChatMessageEntity msg = ChatMessageEntity(
      id: _uuid.v4(),
      conversationId: conversationId,
      senderId: activeUserId,
      senderName: activeUserName,
      senderRole: activeUserRole,
      senderStudentId: activeUserRole.isStudent ? activeUserStudentId : null,
      senderDepartment: activeUserRole.isStudent ? activeUserDepartment : null,
      body: body.trim(),
      replyToId: replyToId,
      imageUrl: imageUrl,
      sharedPostId: sharedPostId,
      createdAt: DateTime.now(),
    );
    try {
      // A trigger updates the conversation's preview and unread state.
      final Map<String, dynamic> saved = await client
          .from('messages')
          .insert(msg.toInsertJson())
          .select()
          .single();
      return ChatMessageEntity.fromJson(saved);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: e.code == '42501'
            ? 'You can no longer message this person.'
            : 'Message not sent (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<void> editMessage(String messageId, String body) async {
    _checkMessage(body);
    await client
        .from('messages')
        .update(<String, dynamic>{
          'body': body.trim(),
          'edited_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', messageId)
        .eq('sender_id', activeUserId);
  }

  @override
  Future<void> deleteMessage(String messageId) async {
    await client
        .from('messages')
        .update(<String, dynamic>{
          'body': '',
          'image_url': null,
          'shared_post_id': null,
          'deleted_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', messageId)
        .eq('sender_id', activeUserId);
  }

  @override
  Future<void> reactToMessage(String messageId, String? emoji) async {
    await client.rpc<void>('react_to_message', params: <String, dynamic>{
      'p_message_id': messageId,
      'p_emoji': emoji,
    });
  }

  @override
  Future<void> markConversationRead(String conversationId) async {
    await client.rpc<void>('mark_conversation_read', params: <String, dynamic>{
      'p_conversation_id': conversationId,
    });
  }

  @override
  Stream<void> watchMessages() {
    late final StreamController<void> controller;
    RealtimeChannel? channel;
    void emit(PostgresChangePayload _) => controller.add(null);
    controller = StreamController<void>(
      onListen: () {
        channel = client
            .channel('direct-messages-$activeUserId')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'messages',
              callback: emit,
            )
            .onPostgresChanges(
              event: PostgresChangeEvent.update,
              schema: 'public',
              table: 'conversations',
              callback: emit,
            )
            .subscribe();
      },
      onCancel: () async {
        if (channel != null) {
          await client.removeChannel(channel!);
        }
        await controller.close();
      },
    );
    return controller.stream;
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

/// A post needs words unless it carries photos or shares another post.
void _checkPost(CommunityPostEntity post, DateTime? lastSubmissionAt) {
  final String text = '${post.title}\n${post.body}'.trim();
  final bool canBeWordless = post.photoUrls.isNotEmpty || post.isRepost;
  SpamProtectionGuard.validateText(
    text.length < 3 && canBeWordless ? 'photo or repost' : text,
    lastSubmissionAt: lastSubmissionAt,
  );
}

void _checkMessage(String body, {String? imageUrl, String? sharedPostId}) {
  if (body.trim().isEmpty && imageUrl == null && sharedPostId == null) {
    throw const AppException(
      code: 'empty_message',
      message: 'Message cannot be empty.',
    );
  }
  if (body.trim().length > 2000) {
    throw const AppException(
      code: 'message_too_long',
      message: 'Messages can be up to 2,000 characters.',
    );
  }
}

/// Local-persistence [CommunityRepository] backed by [SharedPreferences].
class LocalCommunityRepository implements CommunityRepository {
  LocalCommunityRepository(
    this._prefs, {
    this.activeUserId = 'local',
    this.activeUserName = 'Local Student',
    this.activeUserRole = CampusRole.student,
    this.activeUserStudentId = 'STU-1001',
    this.activeUserDepartment = 'Computer Science',
  });

  static const Uuid _uuid = Uuid();

  /// Photos live inside the browser or device preferences when offline.
  static const int maxLocalPhotoBytes = 600 * 1024;

  static const String postsKey = 'unisphere.local.community.posts';
  static const String commentsKey = 'unisphere.local.community.comments';
  static const String conversationsKey = 'unisphere.local.social.conversations';
  static const String messagesKey = 'unisphere.local.social.messages';
  static const String directoryKey = 'unisphere.local.social.directory';
  static const String _blocksKey = 'unisphere.local.social.blocks';
  static const String _reportsKey = 'unisphere.local.social.reports';

  static const List<CampusDirectoryMember> _defaultCampusMembers =
      <CampusDirectoryMember>[
        CampusDirectoryMember(
          userId: 'teacher-sarah-jenkins',
          displayName: 'Prof. Sarah Jenkins',
          role: CampusRole.teacher,
        ),
        CampusDirectoryMember(
          userId: 'teacher-michael-chen',
          displayName: 'Dr. Michael Chen',
          role: CampusRole.teacher,
        ),
        CampusDirectoryMember(
          userId: 'student-aarav-patel',
          displayName: 'Aarav Patel',
          role: CampusRole.student,
          studentIdNumber: 'STU-2041',
          department: 'Computer Science',
        ),
        CampusDirectoryMember(
          userId: 'student-elena-rostova',
          displayName: 'Elena Rostova',
          role: CampusRole.student,
          studentIdNumber: 'STU-3118',
          department: 'Electrical Engineering',
        ),
      ];

  final SharedPreferences _prefs;
  DateTime? _lastSubmissionAt;

  @override
  bool get isCloudBacked => false;

  @override
  final String activeUserId;

  @override
  final String activeUserName;

  @override
  final CampusRole activeUserRole;

  @override
  final String? activeUserStudentId;

  @override
  final String? activeUserDepartment;

  @override
  Future<List<CampusDirectoryMember>> fetchCampusDirectory() async {
    final List<CampusDirectoryMember> custom = _readList(
      directoryKey,
      CampusDirectoryMember.fromJson,
    );
    final Map<String, CampusDirectoryMember> byId =
        <String, CampusDirectoryMember>{
          for (final CampusDirectoryMember m in _defaultCampusMembers)
            m.userId: m,
          for (final CampusDirectoryMember m in custom) m.userId: m,
        };
    byId.remove(activeUserId);
    return byId.values.toList();
  }

  @override
  Future<List<CommunityPostEntity>> fetchPosts() async {
    final List<CommunityPostEntity> list = _readList(
      postsKey,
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
    _checkPost(post, _lastSubmissionAt);
    final CommunityPostEntity stored = post.copyWith(isSynced: false);
    final List<CommunityPostEntity> current = await fetchPosts();
    current.insert(0, stored);
    await _writeList(postsKey, current.map((e) => e.toJson()).toList());
    _lastSubmissionAt = DateTime.now();
    return stored;
  }

  @override
  Future<void> deletePost(String postId) async {
    final List<CommunityPostEntity> current = await fetchPosts();
    current.removeWhere((CommunityPostEntity p) => p.id == postId);
    await _writeList(postsKey, current.map((e) => e.toJson()).toList());

    final List<CommunityCommentEntity> comments = _readList(
      commentsKey,
      CommunityCommentEntity.fromJson,
    );
    comments.removeWhere((CommunityCommentEntity c) => c.postId == postId);
    await _writeList(commentsKey, comments.map((e) => e.toJson()).toList());
  }

  @override
  Future<CommunityPostEntity?> fetchPost(String postId) async {
    for (final CommunityPostEntity p in await fetchPosts()) {
      if (p.id == postId) {
        return p;
      }
    }
    return null;
  }

  Future<CommunityPostEntity> _updatePost(
    String postId,
    CommunityPostEntity Function(CommunityPostEntity post) change,
  ) async {
    final List<CommunityPostEntity> current = await fetchPosts();
    final int idx = current.indexWhere((p) => p.id == postId);
    if (idx < 0) {
      throw const AppException(message: 'Post not found.');
    }
    current[idx] = change(current[idx]);
    await _writeList(postsKey, current.map((e) => e.toJson()).toList());
    return current[idx];
  }

  @override
  Future<CommunityPostEntity> reactToPost(
    String postId,
    PostReaction? reaction,
  ) {
    return _updatePost(
      postId,
      (CommunityPostEntity p) => p.withReaction(activeUserId, reaction),
    );
  }

  @override
  Future<CommunityPostEntity> toggleSavePost(String postId) {
    return _updatePost(
      postId,
      (CommunityPostEntity p) => p.withSaveToggled(activeUserId),
    );
  }

  @override
  Future<CommunityPostEntity> voteOnPoll(String postId, int optionIndex) {
    return _updatePost(
      postId,
      (CommunityPostEntity p) => p.withVote(activeUserId, optionIndex),
    );
  }

  @override
  Future<void> acceptAnswer(String postId, String? commentId) async {
    await _updatePost(
      postId,
      (CommunityPostEntity p) => p.copyWith(
        acceptedCommentId: commentId,
        clearAcceptedComment: commentId == null,
      ),
    );
  }

  @override
  Future<String> uploadPhoto(
    Uint8List bytes, {
    String extension = 'jpg',
  }) async {
    if (bytes.length > maxLocalPhotoBytes) {
      throw const AppException(
        message:
            'This photo is too large to keep offline. Choose a smaller one, or sign in to upload it.',
      );
    }
    final String mime = extension == 'png' ? 'image/png' : 'image/jpeg';
    return 'data:$mime;base64,${base64Encode(bytes)}';
  }

  @override
  Future<List<CommunityCommentEntity>> fetchComments(String postId) async {
    final List<CommunityCommentEntity> all = _readList(
      commentsKey,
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
      commentsKey,
      CommunityCommentEntity.fromJson,
    );
    all.add(comment);
    await _writeList(commentsKey, all.map((e) => e.toJson()).toList());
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
      commentsKey,
      CommunityCommentEntity.fromJson,
    );
    // Replies go with the comment they answer, as they do on the server.
    final Set<String> gone = <String>{commentId};
    int before;
    do {
      before = gone.length;
      gone.addAll(
        all
            .where((CommunityCommentEntity c) => gone.contains(c.parentId))
            .map((CommunityCommentEntity c) => c.id),
      );
    } while (gone.length > before);
    all.removeWhere((CommunityCommentEntity c) => gone.contains(c.id));
    await _writeList(commentsKey, all.map((e) => e.toJson()).toList());

    final int countForPost = all
        .where((CommunityCommentEntity c) => c.postId == postId)
        .length;
    await _updatePostCommentCount(postId, countForPost);
  }

  @override
  Future<void> voteOnComment(String commentId, int vote) async {
    final List<CommunityCommentEntity> all = _readList(
      commentsKey,
      CommunityCommentEntity.fromJson,
    );
    final int idx = all.indexWhere((c) => c.id == commentId);
    if (idx < 0) {
      return;
    }
    final Map<String, int> votes = Map<String, int>.of(all[idx].votes);
    if (vote == 0) {
      votes.remove(activeUserId);
    } else {
      votes[activeUserId] = vote.sign;
    }
    all[idx] = all[idx].copyWith(votes: votes);
    await _writeList(commentsKey, all.map((e) => e.toJson()).toList());
  }

  Future<void> _updatePostCommentCount(String postId, int count) async {
    final List<CommunityPostEntity> posts = await fetchPosts();
    final int idx = posts.indexWhere((p) => p.id == postId);
    if (idx >= 0) {
      posts[idx] = posts[idx].copyWith(commentCount: count);
      await _writeList(postsKey, posts.map((e) => e.toJson()).toList());
    }
  }

  @override
  Future<List<ConversationEntity>> fetchConversations() async {
    final List<ConversationEntity> list = _readList(
      conversationsKey,
      ConversationEntity.fromJson,
    );
    list.sort(
      (ConversationEntity a, ConversationEntity b) =>
          b.activityAt.compareTo(a.activityAt),
    );
    return list;
  }

  @override
  Future<ConversationEntity> openOrCreateConversation({
    required String peerId,
    required String peerName,
    required ConversationContextType contextType,
    CampusRole peerRole = CampusRole.student,
    String? peerStudentId,
    String? peerDepartment,
    String? contextTitle,
  }) async {
    if (peerId == activeUserId) {
      throw const AppException(
        code: 'self_chat',
        message: 'You cannot start a conversation with yourself.',
      );
    }

    final String cleanPeerName = peerName.trim();
    final String? cleanPeerId = peerRole.isStudent &&
            peerStudentId != null &&
            peerStudentId.trim().isNotEmpty
        ? peerStudentId.trim()
        : null;
    final String? cleanPeerDept = peerRole.isStudent &&
            peerDepartment != null &&
            peerDepartment.trim().isNotEmpty
        ? peerDepartment.trim()
        : null;

    await _upsertLocalDirectoryMember(
      CampusDirectoryMember(
        userId: peerId,
        displayName: cleanPeerName,
        role: peerRole,
        studentIdNumber: cleanPeerId,
        department: cleanPeerDept,
      ),
    );

    final List<ConversationEntity> existing = await fetchConversations();
    for (int i = 0; i < existing.length; i++) {
      final ConversationEntity c = existing[i];
      if (c.peerIdFor(activeUserId) == peerId &&
          c.contextType == contextType &&
          c.contextTitle == contextTitle) {
        final bool iAmOne = c.participantOneId == activeUserId;
        final ConversationEntity updated = iAmOne
            ? c.copyWith(
                participantOneName: activeUserName,
                participantOneRole: activeUserRole,
                participantOneStudentId: activeUserRole.isStudent
                    ? activeUserStudentId
                    : null,
                clearParticipantOneStudentId: activeUserRole.isTeacher,
                participantOneDepartment: activeUserRole.isStudent
                    ? activeUserDepartment
                    : null,
                clearParticipantOneDepartment: activeUserRole.isTeacher,
                participantTwoName: cleanPeerName,
                participantTwoRole: peerRole,
                participantTwoStudentId: cleanPeerId,
                clearParticipantTwoStudentId: peerRole.isTeacher,
                participantTwoDepartment: cleanPeerDept,
                clearParticipantTwoDepartment: peerRole.isTeacher,
              )
            : c.copyWith(
                participantOneName: cleanPeerName,
                participantOneRole: peerRole,
                participantOneStudentId: cleanPeerId,
                clearParticipantOneStudentId: peerRole.isTeacher,
                participantOneDepartment: cleanPeerDept,
                clearParticipantOneDepartment: peerRole.isTeacher,
                participantTwoName: activeUserName,
                participantTwoRole: activeUserRole,
                participantTwoStudentId: activeUserRole.isStudent
                    ? activeUserStudentId
                    : null,
                clearParticipantTwoStudentId: activeUserRole.isTeacher,
                participantTwoDepartment: activeUserRole.isStudent
                    ? activeUserDepartment
                    : null,
                clearParticipantTwoDepartment: activeUserRole.isTeacher,
              );
        existing[i] = updated;
        await _writeList(conversationsKey, existing.map((e) => e.toJson()).toList());
        return updated;
      }
    }

    final ConversationEntity created = ConversationEntity(
      id: _uuid.v4(),
      participantOneId: activeUserId,
      participantOneName: activeUserName,
      participantOneRole: activeUserRole,
      participantOneStudentId: activeUserRole.isStudent
          ? activeUserStudentId
          : null,
      participantOneDepartment: activeUserRole.isStudent
          ? activeUserDepartment
          : null,
      participantTwoId: peerId,
      participantTwoName: cleanPeerName,
      participantTwoRole: peerRole,
      participantTwoStudentId: cleanPeerId,
      participantTwoDepartment: cleanPeerDept,
      contextType: contextType,
      contextTitle: contextTitle,
      updatedAt: DateTime.now(),
    );
    existing.insert(0, created);
    await _writeList(conversationsKey, existing.map((e) => e.toJson()).toList());
    return created;
  }

  Future<void> _upsertLocalDirectoryMember(CampusDirectoryMember member) async {
    final List<CampusDirectoryMember> custom = _readList(
      directoryKey,
      CampusDirectoryMember.fromJson,
    );
    final int idx = custom.indexWhere(
      (CampusDirectoryMember m) => m.userId == member.userId,
    );
    if (idx >= 0) {
      custom[idx] = member;
    } else {
      custom.insert(0, member);
    }
    await _writeList(directoryKey, custom.map((e) => e.toJson()).toList());
  }

  @override
  Future<List<ChatMessageEntity>> fetchMessages(String conversationId) async {
    final List<ChatMessageEntity> all = _readList(
      messagesKey,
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
    String? replyToId,
    String? imageUrl,
    String? sharedPostId,
  }) async {
    _checkMessage(body, imageUrl: imageUrl, sharedPostId: sharedPostId);
    final DateTime now = DateTime.now();
    final ChatMessageEntity msg = ChatMessageEntity(
      id: _uuid.v4(),
      conversationId: conversationId,
      senderId: activeUserId,
      senderName: activeUserName,
      senderRole: activeUserRole,
      senderStudentId: activeUserRole.isStudent ? activeUserStudentId : null,
      senderDepartment: activeUserRole.isStudent ? activeUserDepartment : null,
      body: body.trim(),
      replyToId: replyToId,
      imageUrl: imageUrl,
      sharedPostId: sharedPostId,
      createdAt: now,
    );
    final List<ChatMessageEntity> all = _readList(
      messagesKey,
      ChatMessageEntity.fromJson,
    );
    all.add(msg);
    await _writeList(messagesKey, all.map((e) => e.toJson()).toList());

    final List<ConversationEntity> convs = await fetchConversations();
    final int idx = convs.indexWhere((c) => c.id == conversationId);
    if (idx >= 0) {
      final ConversationEntity current = convs[idx];
      final bool iAmOne = current.participantOneId == activeUserId;
      convs[idx] = iAmOne
          ? current.copyWith(
              participantOneName: activeUserName,
              participantOneRole: activeUserRole,
              participantOneStudentId: activeUserRole.isStudent
                  ? activeUserStudentId
                  : null,
              clearParticipantOneStudentId: activeUserRole.isTeacher,
              participantOneDepartment: activeUserRole.isStudent
                  ? activeUserDepartment
                  : null,
              clearParticipantOneDepartment: activeUserRole.isTeacher,
            )
          : current.copyWith(
              participantTwoName: activeUserName,
              participantTwoRole: activeUserRole,
              participantTwoStudentId: activeUserRole.isStudent
                  ? activeUserStudentId
                  : null,
              clearParticipantTwoStudentId: activeUserRole.isTeacher,
              participantTwoDepartment: activeUserRole.isStudent
                  ? activeUserDepartment
                  : null,
              clearParticipantTwoDepartment: activeUserRole.isTeacher,
            );
      convs[idx] = convs[idx].copyWith(
        lastMessagePreview: msg.preview,
        lastMessageAt: now,
        lastMessageSenderId: activeUserId,
        lastRead: <String, DateTime>{...current.lastRead, activeUserId: now},
        updatedAt: now,
      );
      await _writeList(conversationsKey, convs.map((e) => e.toJson()).toList());
    }
    return msg;
  }

  Future<void> _updateMessage(
    String messageId,
    ChatMessageEntity Function(ChatMessageEntity message) change,
  ) async {
    final List<ChatMessageEntity> all = _readList(
      messagesKey,
      ChatMessageEntity.fromJson,
    );
    final int idx = all.indexWhere((ChatMessageEntity m) => m.id == messageId);
    if (idx < 0 || all[idx].isDeleted) {
      return;
    }
    all[idx] = change(all[idx]);
    await _writeList(messagesKey, all.map((e) => e.toJson()).toList());

    // The inbox must not keep showing text that was edited or deleted.
    final String conversationId = all[idx].conversationId;
    final ChatMessageEntity latest = (await fetchMessages(conversationId)).last;
    final List<ConversationEntity> convs = await fetchConversations();
    await _writeList(conversationsKey, <Map<String, dynamic>>[
      for (final ConversationEntity c in convs)
        (c.id == conversationId
                ? c.copyWith(lastMessagePreview: latest.preview)
                : c)
            .toJson(),
    ]);
  }

  @override
  Future<void> editMessage(String messageId, String body) async {
    _checkMessage(body);
    await _updateMessage(
      messageId,
      (ChatMessageEntity m) => m.senderId == activeUserId
          ? m.copyWith(body: body.trim(), editedAt: DateTime.now())
          : m,
    );
  }

  @override
  Future<void> deleteMessage(String messageId) => _updateMessage(
    messageId,
    (ChatMessageEntity m) =>
        m.senderId == activeUserId ? m.asDeleted(DateTime.now()) : m,
  );

  @override
  Future<void> reactToMessage(String messageId, String? emoji) =>
      _updateMessage(
        messageId,
        (ChatMessageEntity m) => m.withReaction(activeUserId, emoji),
      );

  @override
  Future<void> markConversationRead(String conversationId) async {
    final List<ConversationEntity> convs = await fetchConversations();
    final int idx = convs.indexWhere((c) => c.id == conversationId);
    if (idx < 0) {
      return;
    }
    convs[idx] = convs[idx].copyWith(
      lastRead: <String, DateTime>{
        ...convs[idx].lastRead,
        activeUserId: DateTime.now(),
      },
    );
    await _writeList(conversationsKey, convs.map((e) => e.toJson()).toList());
  }

  /// Nothing else can change the data on this device.
  @override
  Stream<void> watchMessages() => const Stream<void>.empty();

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
  ) => LocalJsonStore(_prefs).read(key, parser);

  Future<void> _writeList(String key, List<Map<String, dynamic>> items) =>
      LocalJsonStore(_prefs).write(key, items);
}
