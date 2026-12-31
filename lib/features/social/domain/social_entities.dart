import 'package:flutter/material.dart';
import 'package:unisphere/core/utils/json_maps.dart';

/// A text or photo update that disappears after 24 hours.
class StoryEntity {
  const StoryEntity({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.createdAt,
    required this.expiresAt,
    this.body = '',
    this.ink = 0,
    this.imageUrl,
  });

  static const Duration lifetime = Duration(hours: 24);

  final String id;
  final String authorId;
  final String authorName;
  final String body;

  /// Index into `AppColors.storyInks`.
  final int ink;
  final String? imageUrl;
  final DateTime createdAt;
  final DateTime expiresAt;

  bool isLive(DateTime now) => expiresAt.isAfter(now);

  Map<String, dynamic> toInsertJson() => <String, dynamic>{
        'id': id,
        'author_id': authorId,
        'author_name': authorName,
        'body': body.trim(),
        'ink': ink,
        'image_url': imageUrl,
      };

  Map<String, dynamic> toJson() => <String, dynamic>{
        ...toInsertJson(),
        'created_at': createdAt.toUtc().toIso8601String(),
        'expires_at': expiresAt.toUtc().toIso8601String(),
      };

  factory StoryEntity.fromJson(Map<String, dynamic> json) {
    final DateTime created =
        JsonMaps.date(json['created_at']) ?? DateTime.now();
    return StoryEntity(
      id: json['id'] as String,
      authorId: json['author_id'] as String,
      authorName: (json['author_name'] as String?) ?? 'Student',
      body: (json['body'] as String?) ?? '',
      ink: (json['ink'] as num?)?.toInt() ?? 0,
      imageUrl: json['image_url'] as String?,
      createdAt: created,
      expiresAt:
          JsonMaps.date(json['expires_at']) ?? created.add(StoryEntity.lifetime),
    );
  }
}

/// Everything one person has on their story right now, oldest first.
class StoryGroup {
  const StoryGroup({
    required this.authorId,
    required this.authorName,
    required this.stories,
  });

  final String authorId;
  final String authorName;
  final List<StoryEntity> stories;

  bool isSeen(Set<String> seenIds) =>
      stories.every((StoryEntity s) => seenIds.contains(s.id));

  /// Mine first, then unseen, then seen; newest activity first within each.
  static List<StoryGroup> group(
    Iterable<StoryEntity> stories, {
    required String myId,
    required Set<String> seenIds,
    required DateTime now,
  }) {
    final Map<String, List<StoryEntity>> byAuthor =
        <String, List<StoryEntity>>{};
    for (final StoryEntity s in stories) {
      if (s.isLive(now)) {
        (byAuthor[s.authorId] ??= <StoryEntity>[]).add(s);
      }
    }
    final List<StoryGroup> groups = <StoryGroup>[
      for (final MapEntry<String, List<StoryEntity>> e in byAuthor.entries)
        StoryGroup(
          authorId: e.key,
          authorName: e.value.first.authorName,
          stories: e.value
            ..sort(
              (StoryEntity a, StoryEntity b) =>
                  a.createdAt.compareTo(b.createdAt),
            ),
        ),
    ];
    int rank(StoryGroup g) =>
        g.authorId == myId ? 0 : (g.isSeen(seenIds) ? 2 : 1);
    groups.sort((StoryGroup a, StoryGroup b) {
      final int diff = rank(a) - rank(b);
      return diff != 0
          ? diff
          : b.stories.last.createdAt.compareTo(a.stories.last.createdAt);
    });
    return groups;
  }
}

/// A server for a course, club or hostel, with text channels inside.
class SpaceEntity {
  const SpaceEntity({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.ownerName,
    required this.createdAt,
    this.description = '',
    this.emoji = '📚',
    this.ink = 0,
    this.members = const <String, String>{},
  });

  final String id;
  final String name;
  final String description;
  final String emoji;
  final int ink;
  final String ownerId;
  final String ownerName;
  final DateTime createdAt;

  /// Member name by user id.
  final Map<String, String> members;

  bool isMember(String userId) => members.containsKey(userId);

  SpaceEntity copyWith({Map<String, String>? members}) => SpaceEntity(
        id: id,
        name: name,
        description: description,
        emoji: emoji,
        ink: ink,
        ownerId: ownerId,
        ownerName: ownerName,
        createdAt: createdAt,
        members: members ?? this.members,
      );

  Map<String, dynamic> toInsertJson() => <String, dynamic>{
        'id': id,
        'name': name.trim(),
        'description': description.trim(),
        'emoji': emoji,
        'ink': ink,
        'owner_id': ownerId,
        'owner_name': ownerName,
      };

  Map<String, dynamic> toJson() => <String, dynamic>{
        ...toInsertJson(),
        'created_at': createdAt.toUtc().toIso8601String(),
        'space_members': <Map<String, dynamic>>[
          for (final MapEntry<String, String> m in members.entries)
            <String, dynamic>{'user_id': m.key, 'user_name': m.value},
        ],
      };

  factory SpaceEntity.fromJson(Map<String, dynamic> json) => SpaceEntity(
        id: json['id'] as String,
        name: json['name'] as String,
        description: (json['description'] as String?) ?? '',
        emoji: (json['emoji'] as String?) ?? '📚',
        ink: (json['ink'] as num?)?.toInt() ?? 0,
        ownerId: json['owner_id'] as String,
        ownerName: (json['owner_name'] as String?) ?? 'Student',
        createdAt: JsonMaps.date(json['created_at']) ?? DateTime.now(),
        members: <String, String>{
          for (final Object? m
              in (json['space_members'] as List<Object?>?) ?? const <Object?>[])
            if (m is Map)
              '${m['user_id']}': (m['user_name'] as String?) ?? 'Student',
        },
      );
}

class SpaceChannelEntity {
  const SpaceChannelEntity({
    required this.id,
    required this.spaceId,
    required this.name,
    this.topic = '',
    this.position = 0,
  });

  final String id;
  final String spaceId;

  /// Lower-case letters, digits and dashes, shown with a leading `#`.
  final String name;
  final String topic;
  final int position;

  /// The channels every new space starts with; mirrors `on_space_created()`.
  static const Map<String, String> starters = <String, String>{
    'general': 'Say hello and share news',
    'doubts': 'Ask anything, no question is too small',
    'resources': 'Notes, links and past papers',
  };

  /// Turns what someone typed into a valid channel name; empty if nothing
  /// usable is left.
  static String slug(String raw) {
    final String s = raw
        .toLowerCase()
        .replaceAll(RegExp('[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return s.length > 40 ? s.substring(0, 40) : s;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'space_id': spaceId,
        'name': name,
        'topic': topic.trim(),
        'position': position,
      };

  factory SpaceChannelEntity.fromJson(Map<String, dynamic> json) =>
      SpaceChannelEntity(
        id: json['id'] as String,
        spaceId: json['space_id'] as String,
        name: json['name'] as String,
        topic: (json['topic'] as String?) ?? '',
        position: (json['position'] as num?)?.toInt() ?? 0,
      );
}

/// One idea per swipe: a hook, then the answer on tap.
class BiteEntity {
  const BiteEntity({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.subject,
    required this.hook,
    required this.reveal,
    required this.createdAt,
    this.ink = 0,
    this.likedBy = const <String>[],
  });

  final String id;
  final String authorId;
  final String authorName;
  final String subject;
  final String hook;
  final String reveal;
  final int ink;
  final List<String> likedBy;
  final DateTime createdAt;

  bool isLikedBy(String userId) => likedBy.contains(userId);

  BiteEntity withLikeToggled(String userId) => BiteEntity(
        id: id,
        authorId: authorId,
        authorName: authorName,
        subject: subject,
        hook: hook,
        reveal: reveal,
        ink: ink,
        createdAt: createdAt,
        likedBy: isLikedBy(userId)
            ? likedBy.where((String id) => id != userId).toList()
            : <String>[...likedBy, userId],
      );

  Map<String, dynamic> toInsertJson() => <String, dynamic>{
        'id': id,
        'author_id': authorId,
        'author_name': authorName,
        'subject': subject.trim(),
        'hook': hook.trim(),
        'reveal': reveal.trim(),
        'ink': ink,
      };

  Map<String, dynamic> toJson() => <String, dynamic>{
        ...toInsertJson(),
        'liked_by': likedBy,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  factory BiteEntity.fromJson(Map<String, dynamic> json) => BiteEntity(
        id: json['id'] as String,
        authorId: json['author_id'] as String,
        authorName: (json['author_name'] as String?) ?? 'Student',
        subject: json['subject'] as String,
        hook: json['hook'] as String,
        reveal: json['reveal'] as String,
        ink: (json['ink'] as num?)?.toInt() ?? 0,
        likedBy: JsonMaps.list(json['liked_by']),
        createdAt: JsonMaps.date(json['created_at']) ?? DateTime.now(),
      );
}

enum EventCategory {
  academic('Academic', Icons.school_outlined),
  career('Career', Icons.work_outline_rounded),
  social('Social', Icons.celebration_outlined),
  sports('Sports', Icons.sports_basketball_outlined),
  arts('Arts', Icons.palette_outlined);

  const EventCategory(this.label, this.icon);

  final String label;
  final IconData icon;
}

enum RsvpStatus {
  going('Going'),
  interested('Interested');

  const RsvpStatus(this.label);
  final String label;
}

class CampusEventEntity {
  const CampusEventEntity({
    required this.id,
    required this.organizerId,
    required this.organizerName,
    required this.title,
    required this.location,
    required this.startsAt,
    required this.endsAt,
    this.description = '',
    this.category = EventCategory.social,
    this.rsvps = const <String, String>{},
  });

  final String id;
  final String organizerId;
  final String organizerName;
  final String title;
  final String description;
  final String location;
  final EventCategory category;
  final DateTime startsAt;
  final DateTime endsAt;

  /// [RsvpStatus.name] by user id.
  final Map<String, String> rsvps;

  int countOf(RsvpStatus status) =>
      rsvps.values.where((String v) => v == status.name).length;

  RsvpStatus? rsvpOf(String userId) =>
      RsvpStatus.values.asNameMap()[rsvps[userId]];

  bool isOver(DateTime now) => !endsAt.isAfter(now);

  CampusEventEntity withRsvp(String userId, RsvpStatus? status) {
    final Map<String, String> next = Map<String, String>.of(rsvps)
      ..remove(userId);
    if (status != null) {
      next[userId] = status.name;
    }
    return CampusEventEntity(
      id: id,
      organizerId: organizerId,
      organizerName: organizerName,
      title: title,
      description: description,
      location: location,
      category: category,
      startsAt: startsAt,
      endsAt: endsAt,
      rsvps: next,
    );
  }

  Map<String, dynamic> toInsertJson() => <String, dynamic>{
        'id': id,
        'organizer_id': organizerId,
        'organizer_name': organizerName,
        'title': title.trim(),
        'description': description.trim(),
        'location': location.trim(),
        'category': category.name,
        'starts_at': startsAt.toUtc().toIso8601String(),
        'ends_at': endsAt.toUtc().toIso8601String(),
      };

  Map<String, dynamic> toJson() => <String, dynamic>{
        ...toInsertJson(),
        'rsvps': rsvps,
      };

  factory CampusEventEntity.fromJson(Map<String, dynamic> json) =>
      CampusEventEntity(
        id: json['id'] as String,
        organizerId: json['organizer_id'] as String,
        organizerName: (json['organizer_name'] as String?) ?? 'Student',
        title: json['title'] as String,
        description: (json['description'] as String?) ?? '',
        location: json['location'] as String,
        category:
            EventCategory.values.asNameMap()[json['category']] ??
            EventCategory.social,
        startsAt: DateTime.parse(json['starts_at'] as String).toLocal(),
        endsAt: DateTime.parse(json['ends_at'] as String).toLocal(),
        rsvps: JsonMaps.strings(json['rsvps']),
      );
}
