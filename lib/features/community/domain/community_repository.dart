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
  Future<CommunityPostEntity> toggleLikePost(String postId);
  Future<CommunityPostEntity> toggleSavePost(String postId);
  Future<List<CommunityCommentEntity>> fetchComments(String postId);
  Future<CommunityCommentEntity> addComment(CommunityCommentEntity comment);
  Future<void> deleteComment({
    required String postId,
    required String commentId,
  });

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
  });

  // Trust & Safety Moderation
  Future<List<BlockedUserEntry>> fetchBlockedUsers();
  Future<void> blockUser({
    required String blockedUserId,
    required String blockedUserName,
  });
  Future<void> unblockUser(String blockedUserId);
  Future<void> submitReport(ContentReportEntity report);
}
