import 'package:unisphere/features/social/domain/social_entities.dart';
import 'package:unisphere/shared/models/social_models.dart';

/// Who is acting, as shown to other people.
class SocialIdentity {
  const SocialIdentity({
    required this.id,
    required this.name,
    this.role = CampusRole.student,
  });

  final String id;
  final String name;
  final CampusRole role;
}

/// Contract for the 2.0 social features: stories, follows, spaces, bites and
/// campus events.
abstract interface class SocialRepository {
  // Stories
  Future<List<StoryEntity>> fetchStories();
  Future<void> addStory(StoryEntity story);
  Future<void> deleteStory(String storyId);

  // Follows
  /// Ids of the people I follow.
  Future<Set<String>> fetchFollowing();
  Future<int> countFollowers(String userId);
  Future<void> setFollowing(String userId, {required bool follow});

  // Spaces
  Future<List<SpaceEntity>> fetchSpaces();

  /// Creates the space with me as owner and the starter channels.
  Future<void> createSpace(SpaceEntity space);
  Future<void> joinSpace(String spaceId);
  Future<void> leaveSpace(String spaceId);
  Future<void> deleteSpace(String spaceId);
  Future<List<SpaceChannelEntity>> fetchChannels(String spaceId);
  Future<void> createChannel(SpaceChannelEntity channel);
  Future<List<ChatMessageEntity>> fetchChannelMessages(String channelId);
  Future<void> sendChannelMessage({
    required String channelId,
    required String body,
    String? replyToId,
    String? imageUrl,
    String? sharedPostId,
  });
  Future<void> editChannelMessage(String messageId, String body);

  /// Allowed for the sender, and for the space owner as moderation.
  Future<void> deleteChannelMessage(String messageId);

  /// Sets my emoji; null removes it.
  Future<void> reactToChannelMessage(String messageId, String? emoji);

  /// Emits whenever a message in [channelId] changes on the server.
  Stream<void> watchChannel(String channelId);

  // Bites
  Future<List<BiteEntity>> fetchBites();
  Future<void> addBite(BiteEntity bite);
  Future<void> deleteBite(String biteId);
  Future<void> toggleBiteLike(String biteId);

  // Events
  Future<List<CampusEventEntity>> fetchEvents();
  Future<void> createEvent(CampusEventEntity event);
  Future<void> deleteEvent(String eventId);

  /// Null clears my answer.
  Future<void> rsvp(String eventId, RsvpStatus? status);
}
