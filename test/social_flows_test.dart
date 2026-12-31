import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unisphere/app/router.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/features/community/domain/entities/community_entities.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/community/presentation/widgets/post_tile.dart';
import 'package:unisphere/features/social/data/local_social_repository.dart';
import 'package:unisphere/features/social/domain/social_entities.dart';
import 'package:unisphere/features/social/presentation/providers/social_providers.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';
import 'package:unisphere/features/study/presentation/providers/study_providers.dart';
import 'package:unisphere/shared/models/social_models.dart';

import 'support/test_app.dart';

void main() {
  testWidgets('sample content is offered, labelled and removable', (
    WidgetTester tester,
  ) async {
    final ProviderContainer container = await pumpUniSphere(tester);
    await openRoute(tester, container, AppRoutes.community);
    await tester.tap(find.text('Or look around a sample campus'));
    await tester.pumpAndSettle();
    expect(find.byType(PostTile), findsWidgets);
    expect(find.textContaining('sample content'), findsOneWidget);

    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.byType(PostTile), findsNothing);
  });

  testWidgets('like, save and find the post under Saved', (
    WidgetTester tester,
  ) async {
    final ProviderContainer container = await pumpUniSphere(
      tester,
      sampleCampus: true,
    );
    final String me = container.read(communityRepositoryProvider).activeUserId;
    await openRoute(tester, container, AppRoutes.community);
    final String id = tester
        .widget<PostTile>(find.byType(PostTile).first)
        .post
        .id;
    CommunityPostEntity post() => container
        .read(communityPostsProvider)
        .value!
        .singleWhere((CommunityPostEntity p) => p.id == id);

    final Finder save = find
        .descendant(
          of: find.byKey(ValueKey<String>(id)),
          matching: find.byTooltip('Save post'),
        )
        .first;
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(post().isSavedBy(me), isTrue);

    await container
        .read(communityPostsProvider.notifier)
        .react(post(), PostReaction.love);
    expect(post().reactionOf(me), PostReaction.love);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Saved'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saved'));
    await tester.pumpAndSettle();
    expect(find.byType(PostTile), findsOneWidget);
  });

  testWidgets('reply, react, edit and delete in a chat', (
    WidgetTester tester,
  ) async {
    final ProviderContainer container = await pumpUniSphere(
      tester,
      sampleCampus: true,
    );
    final List<ConversationEntity> chats = await container.read(
      conversationsProvider.future,
    );
    final String chatId = chats.first.id;
    List<ChatMessageEntity> messages() =>
        container.read(chatMessagesProvider(chatId)).value!;
    await openRoute(tester, container, AppRoutes.chatThreadPath(chatId));

    await tester.enterText(find.byType(TextField), 'See you at five');
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();
    expect(messages().last.body, 'See you at five');

    await tester.longPress(find.text('See you at five'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('React with 🔥'));
    await tester.pumpAndSettle();
    expect(messages().last.reactions.values, <String>['🔥']);

    await tester.longPress(find.text('See you at five'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'See you at six');
    await tester.tap(find.byTooltip('Save changes'));
    await tester.pumpAndSettle();
    expect(messages().last.body, 'See you at six');
    expect(messages().last.isEdited, isTrue);

    await tester.longPress(find.text('See you at six'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reply'));
    await tester.pumpAndSettle();
    final String original = messages().last.id;
    await tester.enterText(find.byType(TextField), 'Room 204');
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();
    expect(messages().last.replyToId, original);

    await tester.longPress(find.text('Room 204'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete for everyone'));
    await tester.pumpAndSettle();
    expect(find.text('Message deleted'), findsOneWidget);
    expect(messages().last.body, isEmpty);
    final ConversationEntity inbox = container
        .read(conversationsProvider)
        .value!
        .singleWhere((ConversationEntity c) => c.id == chatId);
    expect(inbox.lastMessagePreview, 'Message deleted');
  });

  testWidgets('unread chats are cleared by opening them', (
    WidgetTester tester,
  ) async {
    final ProviderContainer container = await pumpUniSphere(
      tester,
      sampleCampus: true,
    );
    final String me = container.read(communityRepositoryProvider).activeUserId;
    final List<ConversationEntity> unread = (await container.read(
      conversationsProvider.future,
    )).where((ConversationEntity c) => c.isUnreadFor(me)).toList();
    expect(unread, isNotEmpty);
    final int before = container.read(unreadConversationCountProvider);
    await openRoute(
      tester,
      container,
      AppRoutes.chatThreadPath(unread.first.id),
    );
    expect(container.read(unreadConversationCountProvider), before - 1);
  });

  testWidgets('a bite reveals its answer and becomes a flashcard', (
    WidgetTester tester,
  ) async {
    final ProviderContainer container = await pumpUniSphere(
      tester,
      sampleCampus: true,
    );
    await openRoute(tester, container, AppRoutes.bites);
    final BiteEntity bite = container.read(bitesProvider).value!.first;
    expect(find.text(bite.reveal), findsNothing);
    await tester.tap(find.text(bite.hook));
    await tester.pumpAndSettle();
    expect(find.text(bite.reveal), findsOneWidget);

    await tester.tap(find.byTooltip('Save as flashcard').first);
    await tester.pumpAndSettle();
    final List<FlashcardEntity> cards = await container.read(
      flashcardsProvider.future,
    );
    expect(cards.single.frontText, bite.hook);
  });

  testWidgets('create a space, then talk in it', (WidgetTester tester) async {
    final ProviderContainer container = await pumpUniSphere(tester);
    await openRoute(tester, container, AppRoutes.spaces);
    await tester.tap(find.text('New space'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Robotics');
    await tester.ensureVisible(find.text('Create space'));
    await tester.tap(find.text('Create space'));
    await tester.pumpAndSettle();

    expect(find.text('Robotics'), findsOneWidget);
    expect(find.text('#doubts'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Welcome!');
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome!'), findsOneWidget);
    await tester.tap(find.text('#doubts'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome!'), findsNothing);
  });

  testWidgets('stories play, and answering an event sticks', (
    WidgetTester tester,
  ) async {
    final ProviderContainer container = await pumpUniSphere(
      tester,
      sampleCampus: true,
    );
    await openRoute(tester, container, AppRoutes.community);
    final StoryGroup group = container.read(storyGroupsProvider).first;
    await tester.tap(find.text(group.authorName.split(' ').first).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Reply privately'), findsOneWidget);
    expect(container.read(seenStoriesProvider), contains(group.stories.first.id));
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    await openRoute(tester, container, AppRoutes.events);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Going').first);
    await tester.pumpAndSettle();
    final String me = container.read(communityRepositoryProvider).activeUserId;
    expect(
      container
          .read(eventsProvider)
          .value!
          .where((CampusEventEntity e) => e.rsvpOf(me) == RsvpStatus.going),
      hasLength(1),
    );
  });

  testWidgets('sharing offers copy, and no link while offline', (
    WidgetTester tester,
  ) async {
    final ProviderContainer container = await pumpUniSphere(
      tester,
      sampleCampus: true,
    );
    await openRoute(tester, container, AppRoutes.community);
    await tester.ensureVisible(find.byTooltip('Share post').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Share post').first);
    await tester.pumpAndSettle();
    expect(find.text('Copy text'), findsOneWidget);
    expect(find.text('Copy link'), findsNothing);
  });

  testWidgets('a story link opened before stories load still plays', (
    WidgetTester tester,
  ) async {
    final ProviderContainer first = await pumpUniSphere(
      tester,
      sampleCampus: true,
    );
    await openRoute(tester, first, AppRoutes.community);
    final String saved = (await SharedPreferences.getInstance()).getString(
      LocalSocialRepository.storiesKey,
    )!;
    final StoryEntity story = first.read(storyGroupsProvider).first.stories[0];

    // Start over, the way a page refresh would.
    await tester.pumpWidget(const SizedBox());
    final ProviderContainer container = await pumpUniSphere(
      tester,
      prefs: <String, Object>{LocalSocialRepository.storiesKey: saved},
    );
    container.read(appRouterProvider).go(AppRoutes.storyPath(story.authorId));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('This story has expired.'), findsNothing);
    expect(find.text(story.body), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });
}
