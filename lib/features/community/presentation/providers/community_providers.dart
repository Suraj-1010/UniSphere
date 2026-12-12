import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/services/supabase_service.dart';
import 'package:unisphere/features/authentication/domain/entities/auth_user_entity.dart';
import 'package:unisphere/features/authentication/presentation/providers/auth_providers.dart';
import 'package:unisphere/features/community/data/community_repository_impl.dart';
import 'package:unisphere/features/community/domain/community_repository.dart';
import 'package:unisphere/features/community/domain/entities/community_entities.dart';
import 'package:unisphere/features/profile/domain/entities/student_profile.dart';
import 'package:unisphere/features/profile/presentation/providers/profile_providers.dart';
import 'package:unisphere/features/profile/presentation/providers/user_preferences_provider.dart';
import 'package:unisphere/shared/models/social_models.dart';

final Provider<CommunityRepository> communityRepositoryProvider =
    Provider<CommunityRepository>((Ref ref) {
  final SharedPreferences prefs = ref
      .watch(preferencesServiceProvider)
      .sharedPreferences;
  final SupabaseClient? client = ref.watch(supabaseClientProvider);
  final AuthSessionUser? user = ref.watch(currentAuthUserProvider);
  final StudentProfile? profile = ref
      .watch(currentStudentProfileProvider)
      .value;
  final UserPreferencesState userPrefs = ref.watch(userPreferencesProvider);

  if (client != null && user != null) {
    final CampusRole role = profile?.role ?? userPrefs.campusRole;
    final String name = (profile?.fullName.trim().isNotEmpty ?? false)
        ? profile!.fullName.trim()
        : (user.fullNameMetadata ?? userPrefs.chatDisplayName);
    final String? studentId = role.isStudent
        ? ((profile?.studentIdNumber?.trim().isNotEmpty ?? false)
              ? profile!.studentIdNumber!.trim()
              : userPrefs.studentIdNumber)
        : null;
    final String? department = role.isStudent
        ? ((profile?.department?.trim().isNotEmpty ?? false)
              ? profile!.department!.trim()
              : userPrefs.department)
        : null;
    return SupabaseCommunityRepository(
      client: client,
      prefs: prefs,
      activeUserId: user.id,
      activeUserName: name,
      activeUserRole: role,
      activeUserStudentId: studentId,
      activeUserDepartment: department,
    );
  }
  return LocalCommunityRepository(
    prefs,
    activeUserName: userPrefs.chatDisplayName,
    activeUserRole: userPrefs.campusRole,
    activeUserStudentId: userPrefs.campusRole.isStudent
        ? userPrefs.studentIdNumber
        : null,
    activeUserDepartment: userPrefs.campusRole.isStudent
        ? userPrefs.department
        : null,
  );
});

/// Campus Directory listing available Teachers and Students for 1:1 chat.
final campusDirectoryProvider =
    FutureProvider.autoDispose<List<CampusDirectoryMember>>((Ref ref) async {
  final Set<String> blockedIds = ref.watch(blockedUserIdsProvider);
  final CommunityRepository repo = ref.watch(communityRepositoryProvider);
  final List<CampusDirectoryMember> all = await repo.fetchCampusDirectory();
  return all
      .where(
        (CampusDirectoryMember m) =>
            m.userId != repo.activeUserId && !blockedIds.contains(m.userId),
      )
      .toList();
});

// ---------------------------------------------------------------------------
// Blocked Users & Content Reporting
// ---------------------------------------------------------------------------
class BlockedUsersNotifier extends AsyncNotifier<List<BlockedUserEntry>> {
  @override
  Future<List<BlockedUserEntry>> build() {
    return ref.watch(communityRepositoryProvider).fetchBlockedUsers();
  }

  Future<void> blockUser({
    required String userId,
    required String userName,
  }) async {
    await ref.read(communityRepositoryProvider).blockUser(
          blockedUserId: userId,
          blockedUserName: userName,
        );
    ref.invalidateSelf();
    await future;
  }

  Future<void> unblockUser(String userId) async {
    await ref.read(communityRepositoryProvider).unblockUser(userId);
    ref.invalidateSelf();
    await future;
  }
}

final AsyncNotifierProvider<BlockedUsersNotifier, List<BlockedUserEntry>>
blockedUsersProvider =
    AsyncNotifierProvider<BlockedUsersNotifier, List<BlockedUserEntry>>(
      BlockedUsersNotifier.new,
    );

final Provider<Set<String>> blockedUserIdsProvider = Provider<Set<String>>((
  Ref ref,
) {
  final List<BlockedUserEntry> entries =
      ref.watch(blockedUsersProvider).value ?? const <BlockedUserEntry>[];
  return entries.map((BlockedUserEntry e) => e.blockedUserId).toSet();
});

// ---------------------------------------------------------------------------
// Community Posts & Comments
// ---------------------------------------------------------------------------
class CommunityPostsNotifier extends AsyncNotifier<List<CommunityPostEntity>> {
  @override
  Future<List<CommunityPostEntity>> build() async {
    final Set<String> blockedIds = ref.watch(blockedUserIdsProvider);
    final List<CommunityPostEntity> posts = await ref
        .watch(communityRepositoryProvider)
        .fetchPosts();
    return posts
        .where((CommunityPostEntity p) => !blockedIds.contains(p.authorId))
        .toList();
  }

  Future<CommunityPostEntity> createPost(CommunityPostEntity post) async {
    final CommunityPostEntity saved = await ref
        .read(communityRepositoryProvider)
        .createPost(post);
    ref.invalidateSelf();
    await future;
    return saved;
  }

  Future<void> toggleLike(String postId) async {
    await ref.read(communityRepositoryProvider).toggleLikePost(postId);
    ref.invalidateSelf();
    await future;
  }

  Future<void> toggleSave(String postId) async {
    await ref.read(communityRepositoryProvider).toggleSavePost(postId);
    ref.invalidateSelf();
    await future;
  }

  Future<void> deletePost(String postId) async {
    await ref.read(communityRepositoryProvider).deletePost(postId);
    ref.invalidateSelf();
    await future;
  }
}

final AsyncNotifierProvider<CommunityPostsNotifier, List<CommunityPostEntity>>
communityPostsProvider =
    AsyncNotifierProvider<CommunityPostsNotifier, List<CommunityPostEntity>>(
      CommunityPostsNotifier.new,
    );

final postCommentsProvider = FutureProvider.autoDispose
    .family<List<CommunityCommentEntity>, String>((
      Ref ref,
      String postId,
    ) async {
      final Set<String> blockedIds = ref.watch(blockedUserIdsProvider);
      final List<CommunityCommentEntity> items = await ref
          .watch(communityRepositoryProvider)
          .fetchComments(postId);
      return items
          .where((CommunityCommentEntity c) => !blockedIds.contains(c.authorId))
          .toList();
    });

// ---------------------------------------------------------------------------
// Direct Conversations & Messages
// ---------------------------------------------------------------------------
class ConversationsNotifier extends AsyncNotifier<List<ConversationEntity>> {
  @override
  Future<List<ConversationEntity>> build() async {
    final Set<String> blockedIds = ref.watch(blockedUserIdsProvider);
    final String myId = ref.watch(communityRepositoryProvider).activeUserId;
    final List<ConversationEntity> all = await ref
        .watch(communityRepositoryProvider)
        .fetchConversations();
    return all
        .where(
          (ConversationEntity c) => !blockedIds.contains(c.peerIdFor(myId)),
        )
        .toList();
  }

  Future<ConversationEntity> openOrCreate({
    required String peerId,
    required String peerName,
    required ConversationContextType contextType,
    CampusRole peerRole = CampusRole.student,
    String? peerStudentId,
    String? peerDepartment,
    String? contextTitle,
  }) async {
    final ConversationEntity conv = await ref
        .read(communityRepositoryProvider)
        .openOrCreateConversation(
          peerId: peerId,
          peerName: peerName,
          contextType: contextType,
          peerRole: peerRole,
          peerStudentId: peerStudentId,
          peerDepartment: peerDepartment,
          contextTitle: contextTitle,
        );
    ref.invalidateSelf();
    ref.invalidate(campusDirectoryProvider);
    await future;
    return conv;
  }

  Future<ChatMessageEntity> sendMessage({
    required String conversationId,
    required String body,
  }) async {
    final ChatMessageEntity sent = await ref
        .read(communityRepositoryProvider)
        .sendMessage(conversationId: conversationId, body: body);
    ref.invalidateSelf();
    ref.invalidate(chatMessagesProvider(conversationId));
    await future;
    return sent;
  }
}

final AsyncNotifierProvider<ConversationsNotifier, List<ConversationEntity>>
conversationsProvider =
    AsyncNotifierProvider<ConversationsNotifier, List<ConversationEntity>>(
      ConversationsNotifier.new,
    );

final chatMessagesProvider = FutureProvider.autoDispose
    .family<List<ChatMessageEntity>, String>((
      Ref ref,
      String conversationId,
    ) async {
      return ref
          .watch(communityRepositoryProvider)
          .fetchMessages(conversationId);
    });
