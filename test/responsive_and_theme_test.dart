import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unisphere/app/app.dart';
import 'package:unisphere/app/frame/app_frame.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_theme.dart';
import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/widgets/unisphere_logo.dart';
import 'package:unisphere/features/community/presentation/screens/messaging_screens.dart';
import 'package:unisphere/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:unisphere/features/dashboard/presentation/widgets/dashboard_greeting_header.dart';

Future<Widget> _createTestApp() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [
      preferencesServiceProvider.overrideWithValue(PreferencesService(prefs)),
    ],
    child: const UniSphereApp(),
  );
}

void _configureViewport(WidgetTester tester, Size logicalSize) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = logicalSize;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

int _currentQuickAccessCrossAxisCount(WidgetTester tester) {
  final GridView grid = tester.widget<GridView>(find.byType(GridView).first);
  final SliverGridDelegateWithFixedCrossAxisCount delegate =
      grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
  return delegate.crossAxisCount;
}

bool _isTextTruncated(WidgetTester tester, String label) {
  final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(
    find.text(label).first,
  );
  return paragraph.didExceedMaxLines;
}

void main() {
  group('ResponsiveLayout grid helpers', () {
    test('calculates Quick Access columns cleanly from available width', () {
      expect(ResponsiveLayout.quickAccessColumnsForWidth(296), equals(1));
      expect(ResponsiveLayout.quickAccessColumnsForWidth(343), equals(2));
      expect(ResponsiveLayout.quickAccessColumnsForWidth(639), equals(2));
      expect(ResponsiveLayout.quickAccessColumnsForWidth(640), equals(3));
      expect(ResponsiveLayout.quickAccessColumnsForWidth(960), equals(3));
      expect(ResponsiveLayout.quickAccessColumnsForWidth(1199), equals(3));
      expect(ResponsiveLayout.quickAccessColumnsForWidth(1200), equals(6));
    });
  });

  group('Responsive viewports (320x680, 375x812, 768x1024, 1024x800)', () {
    testWidgets(
      '320x680 ultra-compact viewport aligns 4 header icons, scales nav, and avoids overflow',
      (WidgetTester tester) async {
        _configureViewport(tester, const Size(320, 680));
        await tester.pumpWidget(await _createTestApp());
        await tester.pumpAndSettle();

        final Finder chatBtn = find.byTooltip('Student & Teacher Chat');
        final Finder notifBtn = find.byTooltip('Notifications');
        final Finder settingsBtn = find.byTooltip('Settings');

        expect(find.byType(UniSphereLogo), findsOneWidget);
        expect(
          tester.widget<UniSphereLogo>(find.byType(UniSphereLogo)).size,
          equals(34),
        );
        expect(chatBtn, findsOneWidget);
        expect(notifBtn, findsOneWidget);
        expect(settingsBtn, findsOneWidget);

        // All top-bar action icons stay aligned on a single horizontal row
        expect(
          tester.getCenter(chatBtn).dy,
          closeTo(tester.getCenter(settingsBtn).dy, 0.5),
        );

        // Compact NavigationBar scales down to 62px height with matching 20px icons
        final NavigationBar navBar = tester.widget<NavigationBar>(
          find.byType(NavigationBar),
        );
        expect(navBar.height, equals(62));
        for (final Widget destWidget in navBar.destinations) {
          final NavigationDestination dest =
              destWidget as NavigationDestination;
          final Icon unselectedIcon = dest.icon as Icon;
          final Icon selectedIcon = dest.selectedIcon! as Icon;
          expect(unselectedIcon.size, equals(20));
          expect(selectedIcon.size, equals(20));
        }

        // Scroll to Quick Access and verify 1-column full-width non-truncated titles
        final Finder scrollable = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.text('Student Wallet'),
          180,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();

        expect(_currentQuickAccessCrossAxisCount(tester), equals(1));
        expect(_isTextTruncated(tester, 'Student Wallet'), isFalse);
        expect(_isTextTruncated(tester, 'Skill Exchange'), isFalse);

        // Scroll down through study & attendance cards without RenderFlex overflow
        await tester.scrollUntilVisible(
          find.text('Overall Attendance'),
          220,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text('Daily Study Goal'), findsOneWidget);
        expect(find.text('Overall Attendance'), findsOneWidget);
      },
    );

    testWidgets(
      '375x812 compact phone renders 2-column Quick Access with compact icons and 62px nav',
      (WidgetTester tester) async {
        _configureViewport(tester, const Size(375, 812));
        await tester.pumpWidget(await _createTestApp());
        await tester.pumpAndSettle();

        final NavigationBar navBar = tester.widget<NavigationBar>(
          find.byType(NavigationBar),
        );
        expect(navBar.height, equals(62));

        final Finder scrollable = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.text('Skill Exchange'),
          180,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();

        expect(_currentQuickAccessCrossAxisCount(tester), equals(2));
        expect(find.text('Student Wallet'), findsOneWidget);
        expect(find.text('Skill Exchange'), findsOneWidget);

        // Verify compact tile icon size is scaled down to 18px
        final Icon walletIcon = tester.widget<Icon>(
          find.byIcon(Icons.account_balance_wallet_rounded),
        );
        expect(walletIcon.size, equals(18));
      },
    );

    testWidgets(
      '768x1024 tablet renders 3-column Quick Access, a side rail, and side-by-side study/attendance',
      (WidgetTester tester) async {
        _configureViewport(tester, const Size(768, 1024));
        await tester.pumpWidget(await _createTestApp());
        await tester.pumpAndSettle();

        // The rail replaces the bottom bar from 600px up.
        expect(find.byType(NavigationBar), findsNothing);
        expect(
          tester.getTopLeft(find.byType(DashboardScreen)).dx,
          equals(AppFrame.railWidth),
        );

        expect(_currentQuickAccessCrossAxisCount(tester), equals(3));
        final Icon walletIcon = tester.widget<Icon>(
          find.byIcon(Icons.account_balance_wallet_rounded),
        );
        expect(walletIcon.size, equals(22));

        final Finder scrollable = find
            .descendant(
              of: find.byType(DashboardScreen),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.text('Overall Attendance'),
          200,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();

        // Study & Attendance sit side-by-side on tablet widths
        final double studyY = tester
            .getTopLeft(find.text('Daily Study Goal'))
            .dy;
        final double attendanceY = tester
            .getTopLeft(find.text('Overall Attendance'))
            .dy;
        expect(studyY, closeTo(attendanceY, 2.0));
      },
    );

    testWidgets(
      '1024x800 desktop uses 3 spacious Quick Access columns with zero title truncation',
      (WidgetTester tester) async {
        _configureViewport(tester, const Size(1024, 800));
        await tester.pumpWidget(await _createTestApp());
        await tester.pumpAndSettle();

        expect(_currentQuickAccessCrossAxisCount(tester), equals(3));
        expect(_isTextTruncated(tester, 'Student Wallet'), isFalse);
        expect(_isTextTruncated(tester, 'Skill Exchange'), isFalse);
      },
    );
  });

  group('Top-Bar Chat Navigation & True Dark Hero Greeting Card', () {
    testWidgets(
      'Student & Teacher Chat top-bar button navigates to Messages inbox and back',
      (WidgetTester tester) async {
        _configureViewport(tester, const Size(375, 812));
        await tester.pumpWidget(await _createTestApp());
        await tester.pumpAndSettle();

        final Finder chatButton = find.byTooltip('Student & Teacher Chat');
        expect(chatButton, findsOneWidget);

        await tester.tap(chatButton);
        await tester.pumpAndSettle();

        expect(find.byType(InboxScreen), findsOneWidget);

        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byTooltip('Student & Teacher Chat'), findsOneWidget);
      },
    );

    testWidgets(
      'Dark mode Hero Greeting Card uses dark charcoal gradient (not purple) and dark button text',
      (WidgetTester tester) async {
        _configureViewport(tester, const Size(412, 892));
        await tester.pumpWidget(await _createTestApp());
        await tester.pumpAndSettle();

        // Verify Sign In button text is high-contrast dark in Light Mode
        final Text lightSignInText = tester.widget<Text>(find.text('Sign In'));
        expect(
          lightSignInText.style?.color,
          equals(DashboardGreetingHeader.heroActionForegroundColor),
        );

        // Toggle to Dark Mode from the top-bar action button
        await tester.tap(find.byTooltip('Switch to dark mode'));
        await tester.pumpAndSettle();

        // Inspect DecoratedBoxes inside DashboardGreetingHeader
        final Finder headerDecoratedBoxes = find.descendant(
          of: find.byType(DashboardGreetingHeader),
          matching: find.byType(DecoratedBox),
        );
        final Iterable<DecoratedBox> boxes = tester.widgetList<DecoratedBox>(
          headerDecoratedBoxes,
        );

        final bool hasCharcoalHeroCard = boxes.any((DecoratedBox box) {
          final Decoration decoration = box.decoration;
          if (decoration is! BoxDecoration) {
            return false;
          }
          return decoration.gradient ==
                  DashboardGreetingHeader.darkHeroGradient &&
              decoration.gradient != AppColors.heroGradient &&
              decoration.border != null;
        });
        expect(hasCharcoalHeroCard, isTrue);

        // Verify Sign In button text stays high-contrast dark in Dark Mode too
        final Text darkSignInText = tester.widget<Text>(find.text('Sign In'));
        expect(
          darkSignInText.style?.color,
          equals(const Color(0xFF111827)),
        );
      },
    );
  });

  testWidgets('icon buttons stay visible in both themes', (
    WidgetTester tester,
  ) async {
    for (final ThemeData theme in <ThemeData>[
      AppTheme.lightTheme,
      AppTheme.darkTheme,
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: IconButton(onPressed: () {}, icon: const Icon(Icons.search)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final Color icon = IconTheme.of(
        tester.element(find.byIcon(Icons.search)),
      ).color!;
      final double a = icon.computeLuminance() + 0.05;
      final double b = theme.scaffoldBackgroundColor.computeLuminance() + 0.05;
      expect(a > b ? a / b : b / a, greaterThan(4.5));
    }
  });
}
