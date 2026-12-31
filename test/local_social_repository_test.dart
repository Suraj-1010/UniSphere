import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unisphere/features/social/data/local_social_repository.dart';
import 'package:unisphere/features/social/data/sample_campus.dart';
import 'package:unisphere/features/social/domain/social_entities.dart';
import 'package:unisphere/features/social/domain/social_repository.dart';
import 'package:unisphere/shared/models/social_models.dart';

void main() {
  late SharedPreferences prefs;
  late LocalSocialRepository repo;
  final DateTime now = DateTime.now();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    prefs = await SharedPreferences.getInstance();
    repo = LocalSocialRepository(
      prefs,
      me: const SocialIdentity(id: 'me', name: 'Me'),
    );
  });

  test('stories disappear after a day', () async {
    StoryEntity story(String id, DateTime at) => StoryEntity(
      id: id,
      authorId: 'me',
      authorName: 'Me',
      body: id,
      createdAt: at,
      expiresAt: at.add(StoryEntity.lifetime),
    );
    await repo.addStory(story('old', now.subtract(const Duration(hours: 25))));
    await repo.addStory(story('new', now));
    expect(
      (await repo.fetchStories()).map((StoryEntity s) => s.id),
      <String>['new'],
    );
  });

  test('a new space has me as member and the starter channels', () async {
    await repo.createSpace(
      SpaceEntity(
        id: 's',
        name: 'Maths',
        ownerId: 'me',
        ownerName: 'Me',
        createdAt: now,
      ),
    );
    expect((await repo.fetchSpaces()).single.isMember('me'), isTrue);
    final List<SpaceChannelEntity> channels = await repo.fetchChannels('s');
    expect(
      channels.map((SpaceChannelEntity c) => c.name),
      SpaceChannelEntity.starters.keys,
    );

    await repo.sendChannelMessage(channelId: channels.first.id, body: 'Hi');
    final ChatMessageEntity sent =
        (await repo.fetchChannelMessages(channels.first.id)).single;
    await repo.reactToChannelMessage(sent.id, '🔥');
    await repo.editChannelMessage(sent.id, 'Hello');
    final ChatMessageEntity edited =
        (await repo.fetchChannelMessages(channels.first.id)).single;
    expect(edited.body, 'Hello');
    expect(edited.isEdited, isTrue);
    expect(edited.reactions, <String, String>{'me': '🔥'});

    await repo.deleteSpace('s');
    expect(await repo.fetchSpaces(), isEmpty);
    expect(await repo.fetchChannels('s'), isEmpty);
  });

  test('channel names are always valid', () {
    expect(SpaceChannelEntity.slug('  Exam Prep!! '), 'exam-prep');
    expect(SpaceChannelEntity.slug('***'), '');
    expect(SpaceChannelEntity.slug('a' * 90).length, 40);
  });

  test('an RSVP can be changed and cleared', () async {
    await repo.createEvent(
      CampusEventEntity(
        id: 'e',
        organizerId: 'me',
        organizerName: 'Me',
        title: 'Quiz night',
        location: 'Hall',
        startsAt: now.add(const Duration(days: 1)),
        endsAt: now.add(const Duration(days: 1, hours: 1)),
      ),
    );
    await repo.rsvp('e', RsvpStatus.going);
    await repo.rsvp('e', RsvpStatus.interested);
    expect(
      (await repo.fetchEvents()).single.rsvpOf('me'),
      RsvpStatus.interested,
    );
    await repo.rsvp('e', null);
    expect((await repo.fetchEvents()).single.rsvpOf('me'), isNull);
  });

  test('removing the sample campus leaves my own content alone', () async {
    final SampleCampus sample = SampleCampus(
      prefs,
      myId: 'me',
      myName: 'Me',
    );
    await repo.addStory(
      StoryEntity(
        id: 'mine',
        authorId: 'me',
        authorName: 'Me',
        body: 'mine',
        createdAt: now,
        expiresAt: now.add(StoryEntity.lifetime),
      ),
    );
    await sample.load();
    expect(sample.isLoaded, isTrue);
    expect((await repo.fetchStories()).length, greaterThan(1));
    expect(await repo.fetchSpaces(), isNotEmpty);

    await sample.remove();
    expect(sample.isLoaded, isFalse);
    expect(
      (await repo.fetchStories()).map((StoryEntity s) => s.id),
      <String>['mine'],
    );
    expect(await repo.fetchSpaces(), isEmpty);
    expect(await repo.fetchBites(), isEmpty);
    expect(await repo.fetchEvents(), isEmpty);
  });
}
