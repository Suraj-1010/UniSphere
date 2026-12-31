import 'dart:async';
import 'dart:typed_data';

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

  String get _me => ref.read(communityRepositoryProvider).activeUserId;

  /// Shows [change] at once, then saves it. Puts the old state back if saving
  /// fails, and lets the caller report the error.
  Future<void> _optimistic(
    String postId,
    CommunityPostEntity Function(CommunityPostEntity post) change,
    Future<CommunityPostEntity> Function(CommunityRepository repo) save,
  ) async {
    final List<CommunityPostEntity> before = state.value ?? await future;
    void show(CommunityPostEntity Function(CommunityPostEntity p) update) {
      state = AsyncData<List<CommunityPostEntity>>(<CommunityPostEntity>[
        for (final CommunityPostEntity p
            in state.value ?? const <CommunityPostEntity>[])
          if (p.id == postId) update(p) else p,
      ]);
    }

    show(change);
    try {
      final CommunityPostEntity saved = await save(
        ref.read(communityRepositoryProvider),
      );
      if (!ref.mounted) {
        return;
      }
      show((_) => saved);
      ref.invalidate(_olderPostProvider(postId));
    } on Object {
      if (ref.mounted) {
        for (final CommunityPostEntity old in before) {
          if (old.id == postId) {
            show((_) => old);
          }
        }
      }
      rethrow;
    }
  }

  /// Tapping the reaction I already have removes it.
  Future<void> react(CommunityPostEntity post, PostReaction reaction) {
    final PostReaction? next = post.reactionOf(_me) == reaction
        ? null
        : reaction;
    return _optimistic(
      post.id,
      (CommunityPostEntity p) => p.withReaction(_me, next),
      (CommunityRepository repo) => repo.reactToPost(post.id, next),
    );
  }

  Future<void> vote(String postId, int option) => _optimistic(
        postId,
        (CommunityPostEntity p) => p.withVote(_me, option),
        (CommunityRepository repo) => repo.voteOnPoll(postId, option),
      );

  Future<void> toggleSave(String postId) => _optimistic(
        postId,
        (CommunityPostEntity p) => p.withSaveToggled(_me),
        (CommunityRepository repo) => repo.toggleSavePost(postId),
      );

  Future<void> acceptAnswer(String postId, String? commentId) async {
    await ref
        .read(communityRepositoryProvider)
        .acceptAnswer(postId, commentId);
    await refresh();
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }

  Future<String> uploadPhoto(Uint8List bytes, String extension) => ref
      .read(communityRepositoryProvider)
      .uploadPhoto(bytes, extension: extension);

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

/// A post the feed no longer holds, e.g. opened from an old link.
final _olderPostProvider = FutureProvider.autoDispose
    .family<CommunityPostEntity?, String>((Ref ref, String postId) {
      return ref.watch(communityRepositoryProvider).fetchPost(postId);
    });

/// Any post by id, from the feed when it is there. Hidden for blocked authors.
final postByIdProvider = Provider.autoDispose
    .family<AsyncValue<CommunityPostEntity?>, String>((
      Ref ref,
      String postId,
    ) {
      final AsyncValue<List<CommunityPostEntity>> feed = ref.watch(
        communityPostsProvider,
      );
      for (final CommunityPostEntity p
          in feed.value ?? const <CommunityPostEntity>[]) {
        if (p.id == postId) {
          return AsyncData<CommunityPostEntity?>(p);
        }
      }
      if (!feed.hasValue && feed.isLoading) {
        return const AsyncLoading<CommunityPostEntity?>();
      }
      final Set<String> blocked = ref.watch(blockedUserIdsProvider);
      return ref
          .watch(_olderPostProvider(postId))
          .whenData(
            (CommunityPostEntity? p) =>
                p == null || blocked.contains(p.authorId) ? null : p,
          );
    });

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
/// Ticks whenever the server reports a new, edited or read message, so the
/// inbox and any open thread reload. Never ticks offline.
final StreamProvider<int> _messageChangesProvider = StreamProvider<int>((
  Ref ref,
) {
  int ticks = 0;
  return ref
      .watch(communityRepositoryProvider)
      .watchMessages()
      .map((_) => ++ticks);
});

class ConversationsNotifier extends AsyncNotifier<List<ConversationEntity>> {
  @override
  Future<List<ConversationEntity>> build() async {
    ref.watch(_messageChangesProvider);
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
    String? replyToId,
    String? imageUrl,
    String? sharedPostId,
  }) async {
    final ChatMessageEntity sent = await ref
        .read(communityRepositoryProvider)
        .sendMessage(
          conversationId: conversationId,
          body: body,
          replyToId: replyToId,
          imageUrl: imageUrl,
          sharedPostId: sharedPostId,
        );
    ref.invalidateSelf();
    ref.invalidate(chatMessagesProvider(conversationId));
    await future;
    return sent;
  }

  Future<void> markRead(ConversationEntity conversation) async {
    final CommunityRepository repo = ref.read(communityRepositoryProvider);
    if (!conversation.isUnreadFor(repo.activeUserId)) {
      return;
    }
    await repo.markConversationRead(conversation.id);
    if (ref.mounted) {
      ref.invalidateSelf();
    }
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
      ref.watch(_messageChangesProvider);
      return ref
          .watch(communityRepositoryProvider)
          .fetchMessages(conversationId);
    });

/// How many chats have something new, for the navigation badge.
final Provider<int> unreadConversationCountProvider = Provider<int>((Ref ref) {
  final String me = ref.watch(communityRepositoryProvider).activeUserId;
  return (ref.watch(conversationsProvider).value ??
          const <ConversationEntity>[])
      .where((ConversationEntity c) => c.isUnreadFor(me))
      .length;
});
