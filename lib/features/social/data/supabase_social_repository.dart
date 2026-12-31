import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/features/social/domain/social_entities.dart';
import 'package:unisphere/features/social/domain/social_repository.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:uuid/uuid.dart';

/// Cloud [SocialRepository]. Row-level security and the functions in migration
/// `20261231000009_social_2_0.sql` decide what each person may change.
class SupabaseSocialRepository implements SocialRepository {
  const SupabaseSocialRepository(this._client, {required this.me});

  static const Uuid _uuid = Uuid();

  final SupabaseClient _client;
  final SocialIdentity me;

  Future<T> _guard<T>(String action, Future<T> Function() run) async {
    try {
      return await run();
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: e.code == '23505'
            ? 'Could not $action: that name is already taken.'
            : 'Could not $action (${e.message}).',
        cause: e,
      );
    }
  }

  Future<void> _rpc(String name, Map<String, dynamic> params) =>
      _client.rpc<void>(name, params: params);

  // Stories -------------------------------------------------------------------
  @override
  Future<List<StoryEntity>> fetchStories() =>
      _guard('load stories', () async {
        final List<Map<String, dynamic>> rows = await _client
            .from('stories')
            .select()
            .order('created_at', ascending: true)
            .limit(300);
        return rows.map(StoryEntity.fromJson).toList();
      });

  @override
  Future<void> addStory(StoryEntity story) => _guard(
    'share your story',
    () => _client.from('stories').insert(story.toInsertJson()),
  );

  @override
  Future<void> deleteStory(String storyId) => _guard(
    'delete the story',
    () => _client.from('stories').delete().eq('id', storyId),
  );

  // Follows -------------------------------------------------------------------
  @override
  Future<Set<String>> fetchFollowing() =>
      _guard('load who you follow', () async {
        final List<Map<String, dynamic>> rows = await _client
            .from('follows')
            .select('followee_id')
            .eq('follower_id', me.id);
        return rows
            .map((Map<String, dynamic> r) => r['followee_id'] as String)
            .toSet();
      });

  @override
  Future<int> countFollowers(String userId) => _guard(
    'load followers',
    () => _client.from('follows').count().eq('followee_id', userId),
  );

  @override
  Future<void> setFollowing(String userId, {required bool follow}) =>
      _guard('update who you follow', () async {
        if (follow) {
          await _client.from('follows').upsert(<String, dynamic>{
            'follower_id': me.id,
            'followee_id': userId,
          }, ignoreDuplicates: true);
        } else {
          await _client
              .from('follows')
              .delete()
              .eq('follower_id', me.id)
              .eq('followee_id', userId);
        }
      });

  // Spaces --------------------------------------------------------------------
  @override
  Future<List<SpaceEntity>> fetchSpaces() => _guard('load spaces', () async {
    final List<Map<String, dynamic>> rows = await _client
        .from('spaces')
        .select('*, space_members(user_id, user_name)')
        .order('created_at', ascending: false)
        .limit(100);
    return rows.map(SpaceEntity.fromJson).toList();
  });

  // A trigger adds the owner as a member and the starter channels.
  @override
  Future<void> createSpace(SpaceEntity space) => _guard(
    'create the space',
    () => _client.from('spaces').insert(space.toInsertJson()),
  );

  @override
  Future<void> joinSpace(String spaceId) => _guard(
    'join the space',
    () => _client.from('space_members').upsert(<String, dynamic>{
      'space_id': spaceId,
      'user_id': me.id,
      'user_name': me.name,
    }, ignoreDuplicates: true),
  );

  @override
  Future<void> leaveSpace(String spaceId) => _guard(
    'leave the space',
    () => _client
        .from('space_members')
        .delete()
        .eq('space_id', spaceId)
        .eq('user_id', me.id),
  );

  @override
  Future<void> deleteSpace(String spaceId) => _guard(
    'delete the space',
    () => _client.from('spaces').delete().eq('id', spaceId),
  );

  @override
  Future<List<SpaceChannelEntity>> fetchChannels(String spaceId) =>
      _guard('load channels', () async {
        final List<Map<String, dynamic>> rows = await _client
            .from('space_channels')
            .select()
            .eq('space_id', spaceId)
            .order('position', ascending: true)
            .order('created_at', ascending: true);
        return rows.map(SpaceChannelEntity.fromJson).toList();
      });

  @override
  Future<void> createChannel(SpaceChannelEntity channel) => _guard(
    'create the channel',
    () => _client.from('space_channels').insert(channel.toJson()),
  );

  @override
  Future<List<ChatMessageEntity>> fetchChannelMessages(String channelId) =>
      _guard('load messages', () async {
        final List<Map<String, dynamic>> rows = await _client
            .from('space_messages')
            .select()
            .eq('channel_id', channelId)
            .order('created_at', ascending: false)
            .limit(200);
        return rows.reversed.map(ChatMessageEntity.fromJson).toList();
      });

  @override
  Future<void> sendChannelMessage({
    required String channelId,
    required String body,
    String? replyToId,
    String? imageUrl,
    String? sharedPostId,
  }) => _guard(
    'send the message',
    () => _client.from('space_messages').insert(<String, dynamic>{
      'id': _uuid.v4(),
      'channel_id': channelId,
      'sender_id': me.id,
      'sender_name': me.name,
      'sender_role': me.role.dbValue,
      'body': body.trim(),
      'reply_to_id': replyToId,
      'image_url': imageUrl,
      'shared_post_id': sharedPostId,
    }),
  );

  @override
  Future<void> editChannelMessage(String messageId, String body) => _guard(
    'edit the message',
    () => _client
        .from('space_messages')
        .update(<String, dynamic>{
          'body': body.trim(),
          'edited_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', messageId),
  );

  @override
  Future<void> deleteChannelMessage(String messageId) => _guard(
    'delete the message',
    () => _rpc('delete_space_message', <String, dynamic>{
      'p_message_id': messageId,
    }),
  );

  @override
  Future<void> reactToChannelMessage(String messageId, String? emoji) =>
      _guard(
        'react',
        () => _rpc('react_to_space_message', <String, dynamic>{
          'p_message_id': messageId,
          'p_emoji': emoji,
        }),
      );

  @override
  Stream<void> watchChannel(String channelId) {
    late final StreamController<void> controller;
    RealtimeChannel? channel;
    controller = StreamController<void>(
      onListen: () {
        channel = _client
            .channel('space-channel-$channelId')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'space_messages',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'channel_id',
                value: channelId,
              ),
              callback: (_) => controller.add(null),
            )
            .subscribe();
      },
      onCancel: () async {
        if (channel != null) {
          await _client.removeChannel(channel!);
        }
        await controller.close();
      },
    );
    return controller.stream;
  }

  // Bites ---------------------------------------------------------------------
  @override
  Future<List<BiteEntity>> fetchBites() => _guard('load bites', () async {
    final List<Map<String, dynamic>> rows = await _client
        .from('bites')
        .select()
        .order('created_at', ascending: false)
        .limit(100);
    return rows.map(BiteEntity.fromJson).toList();
  });

  @override
  Future<void> addBite(BiteEntity bite) => _guard(
    'publish the bite',
    () => _client.from('bites').insert(bite.toInsertJson()),
  );

  @override
  Future<void> deleteBite(String biteId) => _guard(
    'delete the bite',
    () => _client.from('bites').delete().eq('id', biteId),
  );

  @override
  Future<void> toggleBiteLike(String biteId) => _guard(
    'like the bite',
    () => _rpc('toggle_bite_like', <String, dynamic>{'p_bite_id': biteId}),
  );

  // Events --------------------------------------------------------------------
  @override
  Future<List<CampusEventEntity>> fetchEvents() =>
      _guard('load events', () async {
        final List<Map<String, dynamic>> rows = await _client
            .from('campus_events')
            .select()
            .gte(
              'ends_at',
              DateTime.now()
                  .subtract(const Duration(days: 30))
                  .toUtc()
                  .toIso8601String(),
            )
            .order('starts_at', ascending: true)
            .limit(200);
        return rows.map(CampusEventEntity.fromJson).toList();
      });

  @override
  Future<void> createEvent(CampusEventEntity event) => _guard(
    'create the event',
    () => _client.from('campus_events').insert(event.toInsertJson()),
  );

  @override
  Future<void> deleteEvent(String eventId) => _guard(
    'delete the event',
    () => _client.from('campus_events').delete().eq('id', eventId),
  );

  @override
  Future<void> rsvp(String eventId, RsvpStatus? status) => _guard(
    'save your answer',
    () => _rpc('rsvp_event', <String, dynamic>{
      'p_event_id': eventId,
      'p_status': status?.name,
    }),
  );
}
