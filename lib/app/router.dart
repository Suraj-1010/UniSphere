import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/widgets/navigation_shell_scaffold.dart';
import 'package:unisphere/core/widgets/unisphere_error_state.dart';
import 'package:unisphere/features/academic/presentation/screens/academic_hub_screen.dart';
import 'package:unisphere/features/academic/presentation/screens/course_detail_screen.dart';
import 'package:unisphere/features/ai_assistant/presentation/screens/ai_assistant_screen.dart';
import 'package:unisphere/features/authentication/domain/entities/auth_user_entity.dart';
import 'package:unisphere/features/authentication/presentation/providers/auth_providers.dart';
import 'package:unisphere/features/authentication/presentation/screens/email_verification_screen.dart';
import 'package:unisphere/features/authentication/presentation/screens/forgot_password_screen.dart';
import 'package:unisphere/features/authentication/presentation/screens/login_screen.dart';
import 'package:unisphere/features/authentication/presentation/screens/register_screen.dart';
import 'package:unisphere/features/authentication/presentation/screens/update_password_screen.dart';
import 'package:unisphere/features/community/presentation/screens/community_screen.dart';
import 'package:unisphere/features/community/presentation/screens/messaging_screens.dart';
import 'package:unisphere/features/community/presentation/screens/post_detail_screen.dart';
import 'package:unisphere/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:unisphere/features/examination/presentation/screens/examination_center_screen.dart';
import 'package:unisphere/features/examination/presentation/screens/quiz_builder_screen.dart';
import 'package:unisphere/features/examination/presentation/screens/quiz_result_screen.dart';
import 'package:unisphere/features/examination/presentation/screens/quiz_runner_screen.dart';
import 'package:unisphere/features/marketplace/presentation/screens/marketplace_screen.dart';
import 'package:unisphere/features/notifications/presentation/screens/notifications_screen.dart';
import 'package:unisphere/features/profile/presentation/screens/account_settings_screen.dart';
import 'package:unisphere/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:unisphere/features/profile/presentation/screens/profile_screen.dart';
import 'package:unisphere/features/profile/presentation/screens/settings_screen.dart';
import 'package:unisphere/features/skill_exchange/presentation/screens/skill_exchange_screen.dart';
import 'package:unisphere/features/social/presentation/screens/bites_screen.dart';
import 'package:unisphere/features/social/presentation/screens/events_screen.dart';
import 'package:unisphere/features/social/presentation/screens/person_screen.dart';
import 'package:unisphere/features/social/presentation/screens/search_screen.dart';
import 'package:unisphere/features/social/presentation/screens/space_detail_screen.dart';
import 'package:unisphere/features/social/presentation/screens/spaces_screen.dart';
import 'package:unisphere/features/social/presentation/screens/story_viewer_screen.dart';
import 'package:unisphere/features/student_tools/presentation/gpa_screen.dart';
import 'package:unisphere/features/student_tools/presentation/streaks_screen.dart';
import 'package:unisphere/features/study/presentation/screens/flashcard_study_screen.dart';
import 'package:unisphere/features/study/presentation/screens/study_hub_screen.dart';
import 'package:unisphere/features/wallet/presentation/screens/wallet_screen.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'rootNavigator',
);

/// Bridges Riverpod authentication changes to GoRouter's `refreshListenable`
/// without recreating the entire [GoRouter] instance on state transitions.
class RouterAuthNotifier extends ChangeNotifier {
  RouterAuthNotifier(Ref ref) {
    ref.listen<AuthSessionUser?>(currentAuthUserProvider, (_, _) {
      notifyListeners();
    });
    ref.listen<bool>(isPasswordRecoveryEventProvider, (_, _) {
      notifyListeners();
    });
  }
}

/// Declarative GoRouter configuration with a stateful 5-branch bottom
/// navigation shell, authentication flows, and protected profile routes.
final Provider<GoRouter> appRouterProvider = Provider<GoRouter>((Ref ref) {
  final RouterAuthNotifier refreshNotifier = RouterAuthNotifier(ref);
  ref.onDispose(refreshNotifier.dispose);

  const Set<String> protectedProfilePaths = <String>{
    AppRoutes.profileSetup,
    AppRoutes.profileEdit,
    AppRoutes.accountSettings,
  };

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppRoutes.home,
    refreshListenable: refreshNotifier,
    redirect: (BuildContext context, GoRouterState state) {
      final bool isRecovery = ref.read(isPasswordRecoveryEventProvider);
      final String path = state.uri.path;

      if (isRecovery && path != AppRoutes.updatePassword) {
        return AppRoutes.updatePassword;
      }

      final AuthSessionUser? user = ref.read(currentAuthUserProvider);
      if (user == null && protectedProfilePaths.contains(path)) {
        return AppRoutes.auth;
      }

      if (user != null &&
          (path == AppRoutes.auth || path == AppRoutes.register)) {
        return AppRoutes.home;
      }

      return null;
    },
    errorBuilder: (BuildContext context, GoRouterState state) {
      return Scaffold(
        appBar: AppBar(title: const Text('Page Not Found')),
        body: UniSphereErrorState(
          title: 'Destination not found',
          message: 'No screen matches "${state.uri}".',
          onRetry: () => context.go(AppRoutes.home),
        ),
      );
    },
    routes: <RouteBase>[
      StatefulShellRoute.indexedStack(
        builder: (
          BuildContext context,
          GoRouterState state,
          StatefulNavigationShell navigationShell,
        ) {
          return NavigationShellScaffold(navigationShell: navigationShell);
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.home,
                name: AppRoutes.homeName,
                builder: (BuildContext context, GoRouterState state) =>
                    const DashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.study,
                name: AppRoutes.studyName,
                builder: (BuildContext context, GoRouterState state) =>
                    const StudyHubScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.academic,
                name: AppRoutes.academicName,
                builder: (BuildContext context, GoRouterState state) =>
                    const AcademicHubScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.community,
                name: AppRoutes.communityName,
                builder: (BuildContext context, GoRouterState state) =>
                    const CommunityScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.profile,
                name: AppRoutes.profileName,
                builder: (BuildContext context, GoRouterState state) =>
                    const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.auth,
        name: AppRoutes.authName,
        builder: (BuildContext context, GoRouterState state) =>
            const LoginScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.register,
        name: AppRoutes.registerName,
        builder: (BuildContext context, GoRouterState state) =>
            const RegisterScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.forgotPassword,
        name: AppRoutes.forgotPasswordName,
        builder: (BuildContext context, GoRouterState state) =>
            const ForgotPasswordScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.updatePassword,
        name: AppRoutes.updatePasswordName,
        builder: (BuildContext context, GoRouterState state) =>
            const UpdatePasswordScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.verifyEmail,
        name: AppRoutes.verifyEmailName,
        builder: (BuildContext context, GoRouterState state) =>
            EmailVerificationScreen(
              initialEmail: state.uri.queryParameters['email'],
            ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.profileSetup,
        name: AppRoutes.profileSetupName,
        builder: (BuildContext context, GoRouterState state) =>
            const EditProfileScreen(isInitialSetup: true),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.profileEdit,
        name: AppRoutes.profileEditName,
        builder: (BuildContext context, GoRouterState state) =>
            const EditProfileScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.accountSettings,
        name: AppRoutes.accountSettingsName,
        builder: (BuildContext context, GoRouterState state) =>
            const AccountSettingsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.courseDetail,
        name: AppRoutes.courseDetailName,
        builder: (BuildContext context, GoRouterState state) =>
            CourseDetailScreen(
              courseId: state.pathParameters['courseId'] ?? '',
            ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.wallet,
        name: AppRoutes.walletName,
        builder: (BuildContext context, GoRouterState state) =>
            const WalletScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.marketplace,
        name: AppRoutes.marketplaceName,
        builder: (BuildContext context, GoRouterState state) =>
            const MarketplaceScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.communityPost,
        name: AppRoutes.communityPostName,
        builder: (BuildContext context, GoRouterState state) =>
            PostDetailScreen(
              postId: state.pathParameters['postId'] ?? '',
            ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.messages,
        name: AppRoutes.messagesName,
        builder: (BuildContext context, GoRouterState state) =>
            const InboxScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.chatThread,
        name: AppRoutes.chatThreadName,
        builder: (BuildContext context, GoRouterState state) =>
            ChatThreadScreen(
              conversationId: state.pathParameters['conversationId'] ?? '',
            ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.skillExchange,
        name: AppRoutes.skillExchangeName,
        builder: (BuildContext context, GoRouterState state) =>
            const SkillExchangeScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.flashcardStudy,
        name: AppRoutes.flashcardStudyName,
        builder: (BuildContext context, GoRouterState state) =>
            FlashcardStudyScreen(
              deckName: state.uri.queryParameters['deck'] ?? 'Deck',
            ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.examinations,
        name: AppRoutes.examinationsName,
        builder: (BuildContext context, GoRouterState state) =>
            const ExaminationCenterScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.quizCreate,
        name: AppRoutes.quizCreateName,
        builder: (BuildContext context, GoRouterState state) =>
            const QuizBuilderScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.quizRunner,
        name: AppRoutes.quizRunnerName,
        builder: (BuildContext context, GoRouterState state) =>
            QuizRunnerScreen(
              quizId: state.pathParameters['quizId'] ?? '',
            ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.quizResult,
        name: AppRoutes.quizResultName,
        builder: (BuildContext context, GoRouterState state) =>
            QuizResultScreen(
              attemptId: state.pathParameters['attemptId'] ?? '',
            ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.aiAssistant,
        name: AppRoutes.aiAssistantName,
        builder: (BuildContext context, GoRouterState state) =>
            const AiAssistantScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.notifications,
        name: AppRoutes.notificationsName,
        builder: (BuildContext context, GoRouterState state) =>
            const NotificationsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.settings,
        name: AppRoutes.settingsName,
        builder: (BuildContext context, GoRouterState state) =>
            const SettingsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.bites,
        name: AppRoutes.bitesName,
        builder: (BuildContext context, GoRouterState state) =>
            const BitesScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.spaces,
        name: AppRoutes.spacesName,
        builder: (BuildContext context, GoRouterState state) =>
            const SpacesScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.spaceDetail,
        name: AppRoutes.spaceDetailName,
        builder: (BuildContext context, GoRouterState state) =>
            SpaceDetailScreen(
              spaceId: state.pathParameters['spaceId'] ?? '',
            ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.events,
        name: AppRoutes.eventsName,
        builder: (BuildContext context, GoRouterState state) =>
            const EventsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.eventDetail,
        name: AppRoutes.eventDetailName,
        builder: (BuildContext context, GoRouterState state) =>
            EventDetailScreen(
              eventId: state.pathParameters['eventId'] ?? '',
            ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.storyViewer,
        name: AppRoutes.storyViewerName,
        builder: (BuildContext context, GoRouterState state) =>
            StoryViewerScreen(
              authorId: state.pathParameters['authorId'] ?? '',
            ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.person,
        name: AppRoutes.personName,
        builder: (BuildContext context, GoRouterState state) =>
            PersonScreen(userId: state.pathParameters['userId'] ?? ''),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.search,
        name: AppRoutes.searchName,
        builder: (BuildContext context, GoRouterState state) =>
            SearchScreen(
              initialQuery: state.uri.queryParameters['q'] ?? '',
            ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.gpa,
        name: AppRoutes.gpaName,
        builder: (BuildContext context, GoRouterState state) =>
            const GpaScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.streaks,
        name: AppRoutes.streaksName,
        builder: (BuildContext context, GoRouterState state) =>
            const StreaksScreen(),
      ),
    ],
  );
});
