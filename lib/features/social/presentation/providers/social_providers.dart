import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/services/supabase_service.dart';
import 'package:unisphere/features/community/domain/community_repository.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/social/data/local_social_repository.dart';
import 'package:unisphere/features/social/data/sample_campus.dart';
import 'package:unisphere/features/social/data/supabase_social_repository.dart';
import 'package:unisphere/features/social/domain/social_entities.dart';
import 'package:unisphere/features/social/domain/social_repository.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:uuid/uuid.dart';

const Uuid _uuid = Uuid();

final Provider<SocialRepository> socialRepositoryProvider =
    Provider<SocialRepository>((Ref ref) {
      final CommunityRepository community = ref.watch(
        communityRepositoryProvider,
      );
      final SocialIdentity me = SocialIdentity(
        id: community.activeUserId,
        name: community.activeUserName,
        role: community.activeUserRole,
      );
      final SupabaseClient? client = ref.watch(supabaseClientProvider);
      if (community.isCloudBacked && client != null) {
        return SupabaseSocialRepository(client, me: me);
      }
      return LocalSocialRepository(
        ref.watch(preferencesServiceProvider).sharedPreferences,
        me: me,
      );
    });

// ---------------------------------------------------------------------------
// Stories
// ---------------------------------------------------------------------------
class StoriesNotifier extends AsyncNotifier<List<StoryEntity>> {
  @override
  Future<List<StoryEntity>> build() async {
    final Set<String> blocked = ref.watch(blockedUserIdsProvider);
    final List<StoryEntity> all = await ref
        .watch(socialRepositoryProvider)
        .fetchStories();
    return all
        .where((StoryEntity s) => !blocked.contains(s.authorId))
        .toList();
  }

  Future<void> add({
    String body = '',
    int ink = 0,
    String? imageUrl,
  }) async {
    final CommunityRepository me = ref.read(communityRepositoryProvider);
    final DateTime now = DateTime.now();
    await ref.read(socialRepositoryProvider).addStory(
          StoryEntity(
            id: _uuid.v4(),
            authorId: me.activeUserId,
            authorName: me.activeUserName,
            body: body,
            ink: ink,
            imageUrl: imageUrl,
            createdAt: now,
            expiresAt: now.add(StoryEntity.lifetime),
          ),
        );
    ref.invalidateSelf();
    await future;
  }

  Future<void> remove(String storyId) async {
    await ref.read(socialRepositoryProvider).deleteStory(storyId);
    ref.invalidateSelf();
    await future;
  }
}

final AsyncNotifierProvider<StoriesNotifier, List<StoryEntity>>
storiesProvider = AsyncNotifierProvider<StoriesNotifier, List<StoryEntity>>(
  StoriesNotifier.new,
);

/// Which stories I have opened, remembered on this device.
class SeenStoriesNotifier extends Notifier<Set<String>> {
  static const String _key = 'unisphere.seen_stories';

  SharedPreferences get _prefs =>
      ref.read(preferencesServiceProvider).sharedPreferences;

  @override
  Set<String> build() =>
      (ref
                  .watch(preferencesServiceProvider)
                  .sharedPreferences
                  .getStringList(_key) ??
              const <String>[])
          .toSet();

  Future<void> markSeen(String storyId) async {
    if (state.contains(storyId)) {
      return;
    }
    state = <String>{...state, storyId};
    // Stories live for a day, so a short history is plenty.
    final List<String> recent = state.toList();
    await _prefs.setStringList(
      _key,
      recent.length > 300 ? recent.sublist(recent.length - 300) : recent,
    );
  }
}

final NotifierProvider<SeenStoriesNotifier, Set<String>> seenStoriesProvider =
    NotifierProvider<SeenStoriesNotifier, Set<String>>(
      SeenStoriesNotifier.new,
    );

final Provider<List<StoryGroup>> storyGroupsProvider =
    Provider<List<StoryGroup>>((Ref ref) {
      return StoryGroup.group(
        ref.watch(storiesProvider).value ?? const <StoryEntity>[],
        myId: ref.watch(communityRepositoryProvider).activeUserId,
        seenIds: ref.watch(seenStoriesProvider),
        now: DateTime.now(),
      );
    });

// ---------------------------------------------------------------------------
// Follows
// ---------------------------------------------------------------------------
class FollowingNotifier extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() =>
      ref.watch(socialRepositoryProvider).fetchFollowing();

  Future<void> toggle(String userId) async {
    final Set<String> before = state.value ?? await future;
    final bool follow = !before.contains(userId);
    state = AsyncData<Set<String>>(<String>{
      ...before.where((String id) => id != userId),
      if (follow) userId,
    });
    try {
      await ref
          .read(socialRepositoryProvider)
          .setFollowing(userId, follow: follow);
      ref.invalidate(followerCountProvider(userId));
    } on Object {
      state = AsyncData<Set<String>>(before);
      rethrow;
    }
  }
}

final AsyncNotifierProvider<FollowingNotifier, Set<String>> followingProvider =
    AsyncNotifierProvider<FollowingNotifier, Set<String>>(
      FollowingNotifier.new,
    );

final followerCountProvider = FutureProvider.autoDispose.family<int, String>((
  Ref ref,
  String userId,
) {
  return ref.watch(socialRepositoryProvider).countFollowers(userId);
});

// ---------------------------------------------------------------------------
// Spaces
// ---------------------------------------------------------------------------
class SpacesNotifier extends AsyncNotifier<List<SpaceEntity>> {
  @override
  Future<List<SpaceEntity>> build() async {
    final Set<String> blocked = ref.watch(blockedUserIdsProvider);
    final List<SpaceEntity> all = await ref
        .watch(socialRepositoryProvider)
        .fetchSpaces();
    return all
        .where((SpaceEntity s) => !blocked.contains(s.ownerId))
        .toList();
  }

  Future<void> _run(
    Future<void> Function(SocialRepository repo) action,
  ) async {
    await action(ref.read(socialRepositoryProvider));
    ref.invalidateSelf();
    await future;
  }

  /// Returns the id of the new space.
  Future<String> create({
    required String name,
    required String description,
    required String emoji,
    required int ink,
  }) async {
    final CommunityRepository me = ref.read(communityRepositoryProvider);
    final SpaceEntity space = SpaceEntity(
      id: _uuid.v4(),
      name: name,
      description: description,
      emoji: emoji,
      ink: ink,
      ownerId: me.activeUserId,
      ownerName: me.activeUserName,
      createdAt: DateTime.now(),
    );
    await _run((SocialRepository r) => r.createSpace(space));
    return space.id;
  }

  Future<void> join(String id) =>
      _run((SocialRepository r) => r.joinSpace(id));
  Future<void> leave(String id) =>
      _run((SocialRepository r) => r.leaveSpace(id));
  Future<void> remove(String id) =>
      _run((SocialRepository r) => r.deleteSpace(id));
}

final AsyncNotifierProvider<SpacesNotifier, List<SpaceEntity>> spacesProvider =
    AsyncNotifierProvider<SpacesNotifier, List<SpaceEntity>>(
      SpacesNotifier.new,
    );

final spaceChannelsProvider = FutureProvider.autoDispose
    .family<List<SpaceChannelEntity>, String>((Ref ref, String spaceId) {
      return ref.watch(socialRepositoryProvider).fetchChannels(spaceId);
    });

final _channelTicksProvider = StreamProvider.autoDispose.family<int, String>((
  Ref ref,
  String channelId,
) {
  int ticks = 0;
  return ref
      .watch(socialRepositoryProvider)
      .watchChannel(channelId)
      .map((_) => ++ticks);
});

final channelMessagesProvider = FutureProvider.autoDispose
    .family<List<ChatMessageEntity>, String>((
      Ref ref,
      String channelId,
    ) async {
      ref.watch(_channelTicksProvider(channelId));
      final Set<String> blocked = ref.watch(blockedUserIdsProvider);
      final List<ChatMessageEntity> all = await ref
          .watch(socialRepositoryProvider)
          .fetchChannelMessages(channelId);
      return all
          .where((ChatMessageEntity m) => !blocked.contains(m.senderId))
          .toList();
    });

// ---------------------------------------------------------------------------
// Bites
// ---------------------------------------------------------------------------
class BitesNotifier extends AsyncNotifier<List<BiteEntity>> {
  @override
  Future<List<BiteEntity>> build() async {
    final Set<String> blocked = ref.watch(blockedUserIdsProvider);
    final List<BiteEntity> all = await ref
        .watch(socialRepositoryProvider)
        .fetchBites();
    return all.where((BiteEntity b) => !blocked.contains(b.authorId)).toList();
  }

  Future<void> add({
    required String subject,
    required String hook,
    required String reveal,
    required int ink,
  }) async {
    final CommunityRepository me = ref.read(communityRepositoryProvider);
    await ref.read(socialRepositoryProvider).addBite(
          BiteEntity(
            id: _uuid.v4(),
            authorId: me.activeUserId,
            authorName: me.activeUserName,
            subject: subject,
            hook: hook,
            reveal: reveal,
            ink: ink,
            createdAt: DateTime.now(),
          ),
        );
    ref.invalidateSelf();
    await future;
  }

  Future<void> remove(String biteId) async {
    await ref.read(socialRepositoryProvider).deleteBite(biteId);
    ref.invalidateSelf();
    await future;
  }

  Future<void> toggleLike(String biteId) async {
    final String me = ref.read(communityRepositoryProvider).activeUserId;
    void flip() {
      state = AsyncData<List<BiteEntity>>(<BiteEntity>[
        for (final BiteEntity b in state.value ?? const <BiteEntity>[])
          if (b.id == biteId) b.withLikeToggled(me) else b,
      ]);
    }

    flip();
    try {
      await ref.read(socialRepositoryProvider).toggleBiteLike(biteId);
    } on Object {
      flip();
      rethrow;
    }
  }
}

final AsyncNotifierProvider<BitesNotifier, List<BiteEntity>> bitesProvider =
    AsyncNotifierProvider<BitesNotifier, List<BiteEntity>>(BitesNotifier.new);

// ---------------------------------------------------------------------------
// Events
// ---------------------------------------------------------------------------
class EventsNotifier extends AsyncNotifier<List<CampusEventEntity>> {
  @override
  Future<List<CampusEventEntity>> build() async {
    final Set<String> blocked = ref.watch(blockedUserIdsProvider);
    final List<CampusEventEntity> all = await ref
        .watch(socialRepositoryProvider)
        .fetchEvents();
    return all
        .where((CampusEventEntity e) => !blocked.contains(e.organizerId))
        .toList();
  }

  Future<void> create({
    required String title,
    required String description,
    required String location,
    required EventCategory category,
    required DateTime startsAt,
    required DateTime endsAt,
  }) async {
    final CommunityRepository me = ref.read(communityRepositoryProvider);
    final SocialRepository repo = ref.read(socialRepositoryProvider);
    final String id = _uuid.v4();
    await repo.createEvent(
      CampusEventEntity(
        id: id,
        organizerId: me.activeUserId,
        organizerName: me.activeUserName,
        title: title,
        description: description,
        location: location,
        category: category,
        startsAt: startsAt,
        endsAt: endsAt,
      ),
    );
    await repo.rsvp(id, RsvpStatus.going);
    ref.invalidateSelf();
    await future;
  }

  Future<void> remove(String eventId) async {
    await ref.read(socialRepositoryProvider).deleteEvent(eventId);
    ref.invalidateSelf();
    await future;
  }

  /// Choosing the answer I already gave clears it.
  Future<void> rsvp(CampusEventEntity event, RsvpStatus status) async {
    final String me = ref.read(communityRepositoryProvider).activeUserId;
    final RsvpStatus? next = event.rsvpOf(me) == status ? null : status;
    void show(CampusEventEntity shown) {
      state = AsyncData<List<CampusEventEntity>>(<CampusEventEntity>[
        for (final CampusEventEntity e
            in state.value ?? const <CampusEventEntity>[])
          if (e.id == shown.id) shown else e,
      ]);
    }

    show(event.withRsvp(me, next));
    try {
      await ref.read(socialRepositoryProvider).rsvp(event.id, next);
    } on Object {
      show(event);
      rethrow;
    }
  }
}

final AsyncNotifierProvider<EventsNotifier, List<CampusEventEntity>>
eventsProvider =
    AsyncNotifierProvider<EventsNotifier, List<CampusEventEntity>>(
      EventsNotifier.new,
    );

// ---------------------------------------------------------------------------
// Sample campus (offline only)
// ---------------------------------------------------------------------------
class SampleCampusNotifier extends Notifier<bool> {
  SampleCampus get _sample => SampleCampus(
    ref.read(preferencesServiceProvider).sharedPreferences,
    myId: ref.read(communityRepositoryProvider).activeUserId,
    myName: ref.read(communityRepositoryProvider).activeUserName,
  );

  /// Whether sample content is on this device right now.
  @override
  bool build() {
    ref.watch(preferencesServiceProvider);
    return _sample.isLoaded;
  }

  Future<void> load() async {
    if (ref.read(communityRepositoryProvider).isCloudBacked) {
      return;
    }
    await _sample.load();
    _reload(loaded: true);
  }

  Future<void> remove() async {
    await _sample.remove();
    _reload(loaded: false);
  }

  void _reload({required bool loaded}) {
    state = loaded;
    ref
      ..invalidate(communityPostsProvider)
      ..invalidate(postCommentsProvider)
      ..invalidate(conversationsProvider)
      ..invalidate(chatMessagesProvider)
      ..invalidate(storiesProvider)
      ..invalidate(followingProvider)
      ..invalidate(spacesProvider)
      ..invalidate(spaceChannelsProvider)
      ..invalidate(channelMessagesProvider)
      ..invalidate(bitesProvider)
      ..invalidate(eventsProvider);
  }
}

final NotifierProvider<SampleCampusNotifier, bool> sampleCampusProvider =
    NotifierProvider<SampleCampusNotifier, bool>(SampleCampusNotifier.new);
