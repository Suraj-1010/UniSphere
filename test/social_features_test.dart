import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:unisphere/app/app.dart';
import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/features/community/domain/entities/community_entities.dart';
import 'package:unisphere/features/marketplace/data/marketplace_repository_impl.dart';
import 'package:unisphere/features/marketplace/domain/entities/marketplace_entities.dart';
import 'package:unisphere/features/skill_exchange/data/skill_exchange_repository_impl.dart';
import 'package:unisphere/features/skill_exchange/domain/entities/skill_entities.dart';

void main() {
  group('SkillMatcher & SpamProtectionGuard', () {
    test(
      'ranks reciprocal skill swaps highest and filters out blocked students',
      () {
        const SkillProfileEntity studentA = SkillProfileEntity(
          id: 'p-a',
          userId: 'user-a',
          studentName: 'Student A',
          teachSkills: <String>['Python', 'Java', 'Mathematics'],
          learnSkills: <String>['Photoshop', 'Video Editing'],
        );
        const SkillProfileEntity studentB = SkillProfileEntity(
          id: 'p-b',
          userId: 'user-b',
          studentName: 'Student B',
          teachSkills: <String>['Photoshop', 'Video Editing'],
          learnSkills: <String>['Python'],
          ratingAverage: 4.8,
          ratingCount: 5,
        );
        const SkillProfileEntity studentC = SkillProfileEntity(
          id: 'p-c',
          userId: 'user-c',
          studentName: 'Student C',
          teachSkills: <String>['Guitar'],
          learnSkills: <String>['French'],
        );

        final List<SkillMatchCandidate> ranked = SkillMatcher.rankCandidates(
          myProfile: studentA,
          allProfiles: const <SkillProfileEntity>[
            studentA,
            studentC,
            studentB,
          ],
          myUserId: 'user-a',
        );

        expect(ranked.length, equals(2));
        expect(ranked.first.profile.userId, equals('user-b'));
        expect(ranked.first.isReciprocalSwap, isTrue);
        expect(
          ranked.first.matchedSkillsToLearn,
          containsAll(<String>['Photoshop', 'Video Editing']),
        );
        expect(ranked.first.matchedSkillsToTeach, equals(<String>['Python']));

        // Blocking user-b removes them from results
        final List<SkillMatchCandidate> afterBlock =
            SkillMatcher.rankCandidates(
              myProfile: studentA,
              allProfiles: const <SkillProfileEntity>[studentB, studentC],
              myUserId: 'user-a',
              blockedUserIds: const <String>{'user-b'},
            );
        expect(afterBlock.single.profile.userId, equals('user-c'));
      },
    );

    test('blocks rapid rate-limited spam and link floods', () {
      final DateTime now = DateTime(2026, 12, 1, 10, 0, 2);
      final DateTime twoSecondsAgo = DateTime(2026, 12, 1, 10, 0, 0);

      expect(
        () => SpamProtectionGuard.validateText(
          'Valid study post',
          lastSubmissionAt: twoSecondsAgo,
          now: now,
        ),
        throwsA(isA<AppException>()),
      );

      expect(
        () => SpamProtectionGuard.validateText(
          'https://a.com https://b.com https://c.com https://d.com',
        ),
        throwsA(isA<AppException>()),
      );

      expect(
        () => SpamProtectionGuard.validateText('Helpful linear algebra notes!'),
        returnsNormally,
      );
    });
  });

  testWidgets(
    'Community discussions, Reciprocal Skill Exchange, Marketplace, and Buyer-Seller Chat work end-to-end',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1236, 2745);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();

      // Seed one peer Skill Profile & one peer Marketplace Listing
      await LocalSkillExchangeRepository(prefs).upsertSkillProfile(
        const SkillProfileEntity(
          id: 'skill-peer-1',
          userId: 'peer-samir',
          studentName: 'Samir Patel',
          universityName: 'MIT',
          teachSkills: <String>['Photoshop', 'Video Editing'],
          learnSkills: <String>['Python'],
        ),
      );

      await LocalMarketplaceRepository(prefs).saveListing(
        MarketplaceListingEntity(
          id: 'listing-1',
          sellerId: 'peer-alex',
          sellerName: 'Alex Rivera',
          title: 'Discrete Math Textbook',
          description: 'Clean hardcover edition, campus library meetup.',
          price: 30.0,
          currencyCode: 'USD',
          category: MarketplaceCategory.textbooks,
          createdAt: DateTime(2026, 12, 1, 8, 0),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesServiceProvider.overrideWithValue(
              PreferencesService(prefs),
            ),
          ],
          child: const UniSphereApp(),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Open Community tab, create a post, and add a comment
      await tester.tap(find.text('Community'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      final Finder postFields = find.byType(TextFormField);
      await tester.enterText(postFields.at(0), 'Tips for Operating Systems?');
      await tester.enterText(
        postFields.at(1),
        'How do you visualize virtual memory page tables?',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(UniSphereButton, 'Publish Post'));
      await tester.pumpAndSettle();
      expect(find.text('Tips for Operating Systems?'), findsOneWidget);

      // Wait past 200ms comment cooldown and post a reply on PostDetailScreen
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Tips for Operating Systems?'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField),
        'Draw multi-level page tables step by step!',
      );
      await tester.tap(find.byTooltip('Post comment'));
      await tester.pumpAndSettle();
      expect(
        find.text('Draw multi-level page tables step by step!'),
        findsOneWidget,
      );

      await tester.pageBack();
      await tester.pumpAndSettle();

      // 2. Open Skill Exchange -> save My Skills -> verify Reciprocal Match
      await tester.tap(find.widgetWithText(UniSphereButton, 'Skill Exchange'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('My Skills'));
      await tester.pumpAndSettle();

      final Finder skillFields = find.byType(TextFormField);
      await tester.enterText(skillFields.at(1), 'Python, Java');
      await tester.enterText(skillFields.at(2), 'Photoshop');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      await tester.tap(
        find.widgetWithText(UniSphereButton, 'Save Skill Profile'),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Matches'));
      await tester.pumpAndSettle();
      expect(find.text('Samir Patel'), findsOneWidget);
      expect(find.text('Reciprocal Match'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      // 3. Open Marketplace -> Message Seller -> send buyer chat message
      await tester.tap(find.widgetWithText(UniSphereButton, 'Marketplace'));
      await tester.pumpAndSettle();
      expect(find.text('Discrete Math Textbook'), findsOneWidget);

      await tester.tap(find.widgetWithText(UniSphereButton, 'Message Seller'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField),
        'Hi Alex! Can we meet by the library at 3 PM?',
      );
      await tester.tap(find.byTooltip('Send message'));
      await tester.pumpAndSettle();

      expect(
        find.text('Hi Alex! Can we meet by the library at 3 PM?'),
        findsOneWidget,
      );
    },
  );
}
