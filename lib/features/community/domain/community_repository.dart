import 'dart:typed_data';

import 'package:unisphere/features/community/domain/entities/community_entities.dart';
import 'package:unisphere/shared/models/social_models.dart';

/// Repository contract for Module 9 (Student Community), Student & Teacher
/// Direct Messaging (`conversations`, `messages`, `student_directory`), and
/// Trust & Safety (`user_blocks`, `content_reports`).
abstract interface class CommunityRepository {
  bool get isCloudBacked;
  String get activeUserId;
  String get activeUserName;
  CampusRole get activeUserRole;
  String? get activeUserStudentId;
  String? get activeUserDepartment;

  // Campus Directory (Students & Teachers)
  Future<List<CampusDirectoryMember>> fetchCampusDirectory();

  // Community Discussions & Comments
  Future<List<CommunityPostEntity>> fetchPosts();
  Future<CommunityPostEntity> createPost(CommunityPostEntity post);
  Future<void> deletePost(String postId);

  /// One post that may be older than the feed; null when it is gone.
  Future<CommunityPostEntity?> fetchPost(String postId);

  /// Sets my reaction; null removes it.
  Future<CommunityPostEntity> reactToPost(
    String postId,
    PostReaction? reaction,
  );
  Future<CommunityPostEntity> voteOnPoll(String postId, int optionIndex);

  /// Marks the best answer on my own post; null clears it.
  Future<void> acceptAnswer(String postId, String? commentId);
  Future<CommunityPostEntity> toggleSavePost(String postId);
  Future<List<CommunityCommentEntity>> fetchComments(String postId);
  Future<CommunityCommentEntity> addComment(CommunityCommentEntity comment);
  Future<void> deleteComment({
    required String postId,
    required String commentId,
  });

  /// [vote] is +1, -1 or 0 to clear.
  Future<void> voteOnComment(String commentId, int vote);

  /// Stores a photo for a post, story or message and returns its URL.
  Future<String> uploadPhoto(Uint8List bytes, {String extension = 'jpg'});

  // Direct Messaging (Student-Teacher Chat, Skill Exchange & Marketplace)
  Future<List<ConversationEntity>> fetchConversations();
  Future<ConversationEntity> openOrCreateConversation({
    required String peerId,
    required String peerName,
    required ConversationContextType contextType,
    CampusRole peerRole = CampusRole.student,
    String? peerStudentId,
    String? peerDepartment,
    String? contextTitle,
  });
  Future<List<ChatMessageEntity>> fetchMessages(String conversationId);
  Future<ChatMessageEntity> sendMessage({
    required String conversationId,
    required String body,
    String? replyToId,
    String? imageUrl,
    String? sharedPostId,
  });
  Future<void> editMessage(String messageId, String body);
  Future<void> deleteMessage(String messageId);

  /// Sets my emoji; null removes it.
  Future<void> reactToMessage(String messageId, String? emoji);
  Future<void> markConversationRead(String conversationId);

  /// Emits whenever messages or conversations change on the server.
  Stream<void> watchMessages();

  // Trust & Safety Moderation
  Future<List<BlockedUserEntry>> fetchBlockedUsers();
  Future<void> blockUser({
    required String blockedUserId,
    required String blockedUserName,
  });
  Future<void> unblockUser(String blockedUserId);
  Future<void> submitReport(ContentReportEntity report);
}
