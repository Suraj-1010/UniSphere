/// Centralized route paths and names for GoRouter navigation.
abstract final class AppRoutes {
  // Primary 5-tab shell destinations
  static const String home = '/';
  static const String study = '/study';
  static const String flashcardStudy = '/study/flashcards';
  static const String academic = '/academic';
  static const String courseDetail = '/academic/course/:courseId';
  static const String community = '/community';
  static const String communityPost = '/community/post/:postId';
  static const String messages = '/messages';
  static const String chatThread = '/messages/:conversationId';
  static const String profile = '/profile';

  // UniSphere 2.0 social & tools
  static const String bites = '/bites';
  static const String spaces = '/spaces';
  static const String spaceDetail = '/spaces/:spaceId';
  static const String events = '/events';
  static const String eventDetail = '/events/:eventId';
  static const String storyViewer = '/stories/:authorId';
  static const String person = '/people/:userId';
  static const String search = '/search';
  static const String gpa = '/gpa';
  static const String streaks = '/streaks';

  static String spacePath(String spaceId) => '/spaces/$spaceId';
  static String eventPath(String eventId) => '/events/$eventId';
  static String storyPath(String authorId) => '/stories/$authorId';
  static String personPath(String userId) => '/people/$userId';
  static String searchPath(String query) =>
      '/search?q=${Uri.encodeQueryComponent(query)}';

  static String courseDetailPath(String courseId) =>
      '/academic/course/$courseId';
  static String communityPostPath(String postId) => '/community/post/$postId';
  static String chatThreadPath(String conversationId) =>
      '/messages/$conversationId';
  static String quizRunnerPath(String quizId) => '/examinations/run/$quizId';
  static String quizResultPath(String attemptId) =>
      '/examinations/result/$attemptId';

  // Authentication & Student Profile routes (Phase 2)
  static const String auth = '/auth';
  static const String register = '/auth/register';
  static const String forgotPassword = '/auth/forgot-password';
  static const String updatePassword = '/auth/update-password';
  static const String verifyEmail = '/auth/verify-email';
  static const String profileSetup = '/profile/setup';
  static const String profileEdit = '/profile/edit';
  static const String accountSettings = '/profile/account-settings';

  // Feature modules accessible from Dashboard & Menus
  static const String wallet = '/wallet';
  static const String marketplace = '/marketplace';
  static const String skillExchange = '/skill-exchange';
  static const String examinations = '/examinations';
  static const String quizCreate = '/examinations/create';
  static const String quizRunner = '/examinations/run/:quizId';
  static const String quizResult = '/examinations/result/:attemptId';
  static const String aiAssistant = '/ai-assistant';
  static const String notifications = '/notifications';
  static const String settings = '/settings';

  // Route names
  static const String homeName = 'home';
  static const String studyName = 'study';
  static const String flashcardStudyName = 'flashcard-study';
  static const String academicName = 'academic';
  static const String courseDetailName = 'course-detail';
  static const String communityName = 'community';
  static const String communityPostName = 'community-post';
  static const String messagesName = 'messages';
  static const String chatThreadName = 'chat-thread';
  static const String profileName = 'profile';
  static const String authName = 'auth';
  static const String registerName = 'register';
  static const String forgotPasswordName = 'forgot-password';
  static const String updatePasswordName = 'update-password';
  static const String verifyEmailName = 'verify-email';
  static const String profileSetupName = 'profile-setup';
  static const String profileEditName = 'profile-edit';
  static const String accountSettingsName = 'account-settings';
  static const String walletName = 'wallet';
  static const String marketplaceName = 'marketplace';
  static const String skillExchangeName = 'skill-exchange';
  static const String examinationsName = 'examinations';
  static const String quizCreateName = 'quiz-create';
  static const String quizRunnerName = 'quiz-runner';
  static const String quizResultName = 'quiz-result';
  static const String aiAssistantName = 'ai-assistant';
  static const String notificationsName = 'notifications';
  static const String settingsName = 'settings';
  static const String bitesName = 'bites';
  static const String spacesName = 'spaces';
  static const String spaceDetailName = 'space-detail';
  static const String eventsName = 'events';
  static const String eventDetailName = 'event-detail';
  static const String storyViewerName = 'story-viewer';
  static const String personName = 'person';
  static const String searchName = 'search';
  static const String gpaName = 'gpa';
  static const String streaksName = 'streaks';
}
