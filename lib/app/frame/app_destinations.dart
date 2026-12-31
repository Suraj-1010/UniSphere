import 'package:flutter/material.dart';
import 'package:unisphere/core/constants/app_routes.dart';

/// One place a student can go from the rail or the sidebar.
class AppDestination {
  const AppDestination({
    required this.label,
    required this.route,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final String route;
  final IconData icon;
  final IconData selectedIcon;

  /// Whether [path] is this destination or one of its sub-pages.
  bool matches(String path) {
    if (route == AppRoutes.home) {
      return path == AppRoutes.home;
    }
    return path == route || path.startsWith('$route/');
  }
}

abstract final class AppDestinations {
  static const AppDestination home = AppDestination(
    label: 'Home',
    route: AppRoutes.home,
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
  );
  static const AppDestination study = AppDestination(
    label: 'Study',
    route: AppRoutes.study,
    icon: Icons.auto_stories_outlined,
    selectedIcon: Icons.auto_stories_rounded,
  );
  static const AppDestination academic = AppDestination(
    label: 'Academic',
    route: AppRoutes.academic,
    icon: Icons.school_outlined,
    selectedIcon: Icons.school_rounded,
  );
  static const AppDestination community = AppDestination(
    label: 'Community',
    route: AppRoutes.community,
    icon: Icons.forum_outlined,
    selectedIcon: Icons.forum_rounded,
  );
  static const AppDestination profile = AppDestination(
    label: 'Profile',
    route: AppRoutes.profile,
    icon: Icons.person_outline_rounded,
    selectedIcon: Icons.person_rounded,
  );
  static const AppDestination messages = AppDestination(
    label: 'Messages',
    route: AppRoutes.messages,
    icon: Icons.chat_bubble_outline_rounded,
    selectedIcon: Icons.chat_bubble_rounded,
  );
  static const AppDestination spaces = AppDestination(
    label: 'Spaces',
    route: AppRoutes.spaces,
    icon: Icons.tag_rounded,
    selectedIcon: Icons.tag_rounded,
  );
  static const AppDestination bites = AppDestination(
    label: 'Bites',
    route: AppRoutes.bites,
    icon: Icons.bolt_outlined,
    selectedIcon: Icons.bolt_rounded,
  );
  static const AppDestination events = AppDestination(
    label: 'Events',
    route: AppRoutes.events,
    icon: Icons.event_outlined,
    selectedIcon: Icons.event_rounded,
  );
  static const AppDestination exams = AppDestination(
    label: 'Exam Center',
    route: AppRoutes.examinations,
    icon: Icons.quiz_outlined,
    selectedIcon: Icons.quiz_rounded,
  );
  static const AppDestination assistant = AppDestination(
    label: 'AI Assistant',
    route: AppRoutes.aiAssistant,
    icon: Icons.auto_awesome_outlined,
    selectedIcon: Icons.auto_awesome_rounded,
  );
  static const AppDestination gpa = AppDestination(
    label: 'GPA Calculator',
    route: AppRoutes.gpa,
    icon: Icons.calculate_outlined,
    selectedIcon: Icons.calculate_rounded,
  );
  static const AppDestination streaks = AppDestination(
    label: 'Streak & Badges',
    route: AppRoutes.streaks,
    icon: Icons.local_fire_department_outlined,
    selectedIcon: Icons.local_fire_department_rounded,
  );
  static const AppDestination wallet = AppDestination(
    label: 'Wallet',
    route: AppRoutes.wallet,
    icon: Icons.account_balance_wallet_outlined,
    selectedIcon: Icons.account_balance_wallet,
  );
  static const AppDestination marketplace = AppDestination(
    label: 'Marketplace',
    route: AppRoutes.marketplace,
    icon: Icons.storefront_outlined,
    selectedIcon: Icons.storefront,
  );
  static const AppDestination skills = AppDestination(
    label: 'Skill Exchange',
    route: AppRoutes.skillExchange,
    icon: Icons.handshake_outlined,
    selectedIcon: Icons.handshake,
  );

  /// The five phone tabs, in branch order.
  static const List<AppDestination> primary = <AppDestination>[
    home,
    study,
    academic,
    community,
    profile,
  ];

  /// Tablet rail.
  static const List<AppDestination> rail = <AppDestination>[
    home,
    study,
    academic,
    community,
    messages,
    spaces,
    bites,
    events,
    profile,
  ];

  /// Desktop sidebar, grouped by what the student is doing.
  static const Map<String, List<AppDestination>> sidebar =
      <String, List<AppDestination>>{
        '': <AppDestination>[home, community, messages, spaces, bites, events],
        'Learn': <AppDestination>[
          study,
          academic,
          exams,
          assistant,
          gpa,
          streaks,
        ],
        'Campus life': <AppDestination>[wallet, marketplace, skills],
      };
}
