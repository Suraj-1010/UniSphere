import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unisphere/app/frame/app_frame.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/features/community/domain/entities/community_entities.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/community/presentation/screens/community_screen.dart';
import 'package:unisphere/features/community/presentation/widgets/community_side_column.dart';
import 'package:unisphere/features/social/domain/social_entities.dart';
import 'package:unisphere/features/social/presentation/providers/social_providers.dart';
import 'package:unisphere/shared/models/social_models.dart';

import 'support/test_app.dart';

/// Every new screen, with real content, at every size. A layout overflow
/// anywhere fails the test by itself.
Future<void> _visitEverything(
  WidgetTester tester,
  ProviderContainer container,
) async {
  final List<CommunityPostEntity> posts = await container.read(
    communityPostsProvider.future,
  );
  final List<SpaceEntity> spaces = await container.read(spacesProvider.future);
  final List<CampusEventEntity> events = await container.read(
    eventsProvider.future,
  );
  final List<ConversationEntity> chats = await container.read(
    conversationsProvider.future,
  );
  for (final String route in <String>[
    AppRoutes.home,
    AppRoutes.community,
    AppRoutes.messages,
    AppRoutes.bites,
    AppRoutes.spaces,
    AppRoutes.events,
    AppRoutes.gpa,
    AppRoutes.streaks,
    AppRoutes.search,
    AppRoutes.searchPath('a'),
    AppRoutes.study,
    AppRoutes.academic,
    AppRoutes.profile,
    AppRoutes.wallet,
    AppRoutes.marketplace,
    AppRoutes.skillExchange,
    AppRoutes.examinations,
    AppRoutes.aiAssistant,
    AppRoutes.settings,
    AppRoutes.notifications,
    AppRoutes.eventPath(events.first.id),
    AppRoutes.personPath(posts.first.authorId),
    for (final CommunityPostEntity p in posts) AppRoutes.communityPostPath(p.id),
    for (final SpaceEntity s in spaces) AppRoutes.spacePath(s.id),
    for (final ConversationEntity c in chats) AppRoutes.chatThreadPath(c.id),
  ]) {
    await openRoute(tester, container, route);
    expect(tester.takeException(), isNull, reason: route);
  }
}

void main() {
  for (final (String name, Size size) in <(String, Size)>[
    ('small phone', smallPhone),
    ('phone', phone),
    ('phone on its side', const Size(844, 390)),
    ('tablet', tablet),
    ('desktop', desktop),
  ]) {
    testWidgets('every screen fits a $name', (WidgetTester tester) async {
      final ProviderContainer container = await pumpUniSphere(
        tester,
        size: size,
        sampleCampus: true,
      );
      await _visitEverything(tester, container);
    });
  }

  testWidgets('every screen survives large text on a phone', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final ProviderContainer container = await pumpUniSphere(
      tester,
      sampleCampus: true,
    );
    await _visitEverything(tester, container);
  });

  testWidgets('navigation is a bar, then a rail, then a sidebar', (
    WidgetTester tester,
  ) async {
    final ProviderContainer container = await pumpUniSphere(tester);
    await openRoute(tester, container, AppRoutes.community);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(tester.getTopLeft(find.byType(CommunityScreen)).dx, 0);

    tester.view.physicalSize = tablet;
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsNothing);
    expect(
      tester.getTopLeft(find.byType(CommunityScreen)).dx,
      AppFrame.railWidth,
    );

    tester.view.physicalSize = desktop;
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.byType(CommunityScreen)).dx,
      AppFrame.sidebarWidth,
    );
    expect(find.byType(CommunitySideColumn), findsOneWidget);
  });
}
