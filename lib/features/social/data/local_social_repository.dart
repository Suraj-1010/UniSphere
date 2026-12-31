import 'package:shared_preferences/shared_preferences.dart';
import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/core/utils/local_json_store.dart';
import 'package:unisphere/features/social/domain/social_entities.dart';
import 'package:unisphere/features/social/domain/social_repository.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:uuid/uuid.dart';

/// Offline [SocialRepository]: everything stays on this device.
class LocalSocialRepository implements SocialRepository {
  LocalSocialRepository(SharedPreferences prefs, {required this.me})
    : _store = LocalJsonStore(prefs);

  static const String storiesKey = 'unisphere.local.social.stories';
  static const String followsKey = 'unisphere.local.social.follows';
  static const String spacesKey = 'unisphere.local.social.spaces';
  static const String channelsKey = 'unisphere.local.social.space_channels';
  static const String spaceMessagesKey =
      'unisphere.local.social.space_messages';
  static const String bitesKey = 'unisphere.local.social.bites';
  static const String eventsKey = 'unisphere.local.social.events';

  static const Uuid _uuid = Uuid();

  final SocialIdentity me;
  final LocalJsonStore _store;

  Future<void> _add(String key, Map<String, dynamic> item) =>
      _store.write(key, <Map<String, dynamic>>[..._store.readMaps(key), item]);

  Future<void> _remove(
    String key,
    bool Function(Map<String, dynamic> item) test,
  ) => _store.write(
    key,
    _store.readMaps(key)..removeWhere(test),
  );

  Future<void> _update(
    String key,
    String id,
    Map<String, dynamic> Function(Map<String, dynamic> item) change,
  ) => _store.write(key, <Map<String, dynamic>>[
    for (final Map<String, dynamic> m in _store.readMaps(key))
      if (m['id'] == id) change(m) else m,
  ]);

  // Stories -------------------------------------------------------------------
  @override
  Future<List<StoryEntity>> fetchStories() async {
    final DateTime now = DateTime.now();
    return _store
        .read(storiesKey, StoryEntity.fromJson)
        .where((StoryEntity s) => s.isLive(now))
        .toList();
  }

  @override
  Future<void> addStory(StoryEntity story) async {
    // Expired stories are dropped here so photos do not pile up on the device.
    final List<StoryEntity> live = await fetchStories();
    await _store.write(storiesKey, <Map<String, dynamic>>[
      for (final StoryEntity s in <StoryEntity>[...live, story]) s.toJson(),
    ]);
  }

  @override
  Future<void> deleteStory(String storyId) => _remove(
    storiesKey,
    (Map<String, dynamic> m) =>
        m['id'] == storyId && m['author_id'] == me.id,
  );

  // Follows -------------------------------------------------------------------
  @override
  Future<Set<String>> fetchFollowing() async => _store
      .readMaps(followsKey)
      .map((Map<String, dynamic> m) => m['followee_id'] as String)
      .toSet();

  @override
  Future<int> countFollowers(String userId) async =>
      (await fetchFollowing()).contains(userId) ? 1 : 0;

  @override
  Future<void> setFollowing(String userId, {required bool follow}) async {
    if (userId == me.id) {
      return;
    }
    await _remove(
      followsKey,
      (Map<String, dynamic> m) => m['followee_id'] == userId,
    );
    if (follow) {
      await _add(followsKey, <String, dynamic>{'followee_id': userId});
    }
  }

  // Spaces --------------------------------------------------------------------
  @override
  Future<List<SpaceEntity>> fetchSpaces() async =>
      _store.read(spacesKey, SpaceEntity.fromJson);

  @override
  Future<void> createSpace(SpaceEntity space) async {
    await _add(
      spacesKey,
      space.copyWith(members: <String, String>{me.id: me.name}).toJson(),
    );
    int position = 0;
    for (final MapEntry<String, String> c
        in SpaceChannelEntity.starters.entries) {
      await _add(
        channelsKey,
        SpaceChannelEntity(
          id: _uuid.v4(),
          spaceId: space.id,
          name: c.key,
          topic: c.value,
          position: position++,
        ).toJson(),
      );
    }
  }

  Future<void> _changeMembers(
    String spaceId,
    void Function(Map<String, String> members) change,
  ) => _update(spacesKey, spaceId, (Map<String, dynamic> m) {
    final SpaceEntity space = SpaceEntity.fromJson(m);
    final Map<String, String> members = Map<String, String>.of(space.members);
    change(members);
    return space.copyWith(members: members).toJson();
  });

  @override
  Future<void> joinSpace(String spaceId) => _changeMembers(
    spaceId,
    (Map<String, String> members) => members[me.id] = me.name,
  );

  @override
  Future<void> leaveSpace(String spaceId) => _changeMembers(
    spaceId,
    (Map<String, String> members) => members.remove(me.id),
  );

  @override
  Future<void> deleteSpace(String spaceId) async {
    final Set<String> channelIds = (await fetchChannels(
      spaceId,
    )).map((SpaceChannelEntity c) => c.id).toSet();
    await _remove(
      spaceMessagesKey,
      (Map<String, dynamic> m) => channelIds.contains(m['conversation_id']),
    );
    await _remove(
      channelsKey,
      (Map<String, dynamic> m) => m['space_id'] == spaceId,
    );
    await _remove(spacesKey, (Map<String, dynamic> m) => m['id'] == spaceId);
  }

  @override
  Future<List<SpaceChannelEntity>> fetchChannels(String spaceId) async =>
      _store
          .read(channelsKey, SpaceChannelEntity.fromJson)
          .where((SpaceChannelEntity c) => c.spaceId == spaceId)
          .toList()
        ..sort(
          (SpaceChannelEntity a, SpaceChannelEntity b) =>
              a.position - b.position,
        );

  @override
  Future<void> createChannel(SpaceChannelEntity channel) async {
    final List<SpaceChannelEntity> existing = await fetchChannels(
      channel.spaceId,
    );
    if (existing.any((SpaceChannelEntity c) => c.name == channel.name)) {
      throw AppException(message: '#${channel.name} already exists.');
    }
    await _add(channelsKey, channel.toJson());
  }

  @override
  Future<List<ChatMessageEntity>> fetchChannelMessages(
    String channelId,
  ) async =>
      _store
          .read(spaceMessagesKey, ChatMessageEntity.fromJson)
          .where((ChatMessageEntity m) => m.conversationId == channelId)
          .toList()
        ..sort(
          (ChatMessageEntity a, ChatMessageEntity b) =>
              a.createdAt.compareTo(b.createdAt),
        );

  @override
  Future<void> sendChannelMessage({
    required String channelId,
    required String body,
    String? replyToId,
    String? imageUrl,
    String? sharedPostId,
  }) => _add(
    spaceMessagesKey,
    ChatMessageEntity(
      id: _uuid.v4(),
      conversationId: channelId,
      senderId: me.id,
      senderName: me.name,
      senderRole: me.role,
      body: body.trim(),
      replyToId: replyToId,
      imageUrl: imageUrl,
      sharedPostId: sharedPostId,
      createdAt: DateTime.now(),
    ).toJson(),
  );

  Future<void> _updateMessage(
    String messageId,
    ChatMessageEntity Function(ChatMessageEntity message) change,
  ) => _update(spaceMessagesKey, messageId, (Map<String, dynamic> m) {
    final ChatMessageEntity message = ChatMessageEntity.fromJson(m);
    return message.isDeleted ? m : change(message).toJson();
  });

  @override
  Future<void> editChannelMessage(String messageId, String body) =>
      _updateMessage(
        messageId,
        (ChatMessageEntity m) => m.senderId == me.id
            ? m.copyWith(body: body.trim(), editedAt: DateTime.now())
            : m,
      );

  @override
  Future<void> deleteChannelMessage(String messageId) => _updateMessage(
    messageId,
    (ChatMessageEntity m) => m.asDeleted(DateTime.now()),
  );

  @override
  Future<void> reactToChannelMessage(String messageId, String? emoji) =>
      _updateMessage(
        messageId,
        (ChatMessageEntity m) => m.withReaction(me.id, emoji),
      );

  @override
  Stream<void> watchChannel(String channelId) => const Stream<void>.empty();

  // Bites ---------------------------------------------------------------------
  @override
  Future<List<BiteEntity>> fetchBites() async =>
      _store.read(bitesKey, BiteEntity.fromJson)..sort(
        (BiteEntity a, BiteEntity b) => b.createdAt.compareTo(a.createdAt),
      );

  @override
  Future<void> addBite(BiteEntity bite) => _add(bitesKey, bite.toJson());

  @override
  Future<void> deleteBite(String biteId) => _remove(
    bitesKey,
    (Map<String, dynamic> m) => m['id'] == biteId && m['author_id'] == me.id,
  );

  @override
  Future<void> toggleBiteLike(String biteId) => _update(
    bitesKey,
    biteId,
    (Map<String, dynamic> m) =>
        BiteEntity.fromJson(m).withLikeToggled(me.id).toJson(),
  );

  // Events --------------------------------------------------------------------
  @override
  Future<List<CampusEventEntity>> fetchEvents() async =>
      _store.read(eventsKey, CampusEventEntity.fromJson)..sort(
        (CampusEventEntity a, CampusEventEntity b) =>
            a.startsAt.compareTo(b.startsAt),
      );

  @override
  Future<void> createEvent(CampusEventEntity event) =>
      _add(eventsKey, event.toJson());

  @override
  Future<void> deleteEvent(String eventId) => _remove(
    eventsKey,
    (Map<String, dynamic> m) =>
        m['id'] == eventId && m['organizer_id'] == me.id,
  );

  @override
  Future<void> rsvp(String eventId, RsvpStatus? status) => _update(
    eventsKey,
    eventId,
    (Map<String, dynamic> m) =>
        CampusEventEntity.fromJson(m).withRsvp(me.id, status).toJson(),
  );
}
