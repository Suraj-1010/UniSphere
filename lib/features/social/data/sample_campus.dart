import 'package:shared_preferences/shared_preferences.dart';
import 'package:unisphere/core/utils/local_json_store.dart';
import 'package:unisphere/features/community/data/community_repository_impl.dart';
import 'package:unisphere/features/community/domain/entities/community_entities.dart';
import 'package:unisphere/features/community/domain/feed_ranking.dart';
import 'package:unisphere/features/social/data/local_social_repository.dart';
import 'package:unisphere/features/social/domain/social_entities.dart';
import 'package:unisphere/shared/models/social_models.dart';

/// Opt-in example content so the offline app is not empty on first launch.
///
/// Every record's id starts with [prefix]: that is how the app labels it as a
/// sample and how [remove] finds it. It is only ever written to this device.
class SampleCampus {
  SampleCampus(
    SharedPreferences prefs, {
    required this.myId,
    required this.myName,
    DateTime? now,
  }) : _store = LocalJsonStore(prefs),
       _now = now ?? DateTime.now();

  static const String prefix = 'sample-';

  static bool isSample(String id) => id.startsWith(prefix);

  static const List<String> _keys = <String>[
    LocalCommunityRepository.postsKey,
    LocalCommunityRepository.commentsKey,
    LocalCommunityRepository.conversationsKey,
    LocalCommunityRepository.messagesKey,
    LocalSocialRepository.storiesKey,
    LocalSocialRepository.spacesKey,
    LocalSocialRepository.channelsKey,
    LocalSocialRepository.spaceMessagesKey,
    LocalSocialRepository.bitesKey,
    LocalSocialRepository.eventsKey,
  ];

  /// Fields that point at another record. What someone added underneath a
  /// sample goes when the sample goes.
  static const List<String> _parentFields = <String>[
    'id',
    'post_id',
    'conversation_id',
    'space_id',
  ];

  final String myId;
  final String myName;
  final LocalJsonStore _store;
  final DateTime _now;

  bool get isLoaded => _keys.any(
    (String key) => _store
        .readMaps(key)
        .any((Map<String, dynamic> m) => isSample(m['id'] as String)),
  );

  Future<void> remove() async {
    for (final String key in _keys) {
      await _store.write(
        key,
        _store.readMaps(key)..removeWhere(
          (Map<String, dynamic> m) => _parentFields.any(
            (String f) => m[f] is String && isSample(m[f] as String),
          ),
        ),
      );
    }
  }

  Future<void> load() async {
    await remove();
    final Map<String, List<Map<String, dynamic>>> content =
        <String, List<Map<String, dynamic>>>{
          LocalCommunityRepository.postsKey: _posts(),
          LocalCommunityRepository.commentsKey: _comments(),
          LocalCommunityRepository.conversationsKey: _conversations(),
          LocalCommunityRepository.messagesKey: _messages(),
          LocalSocialRepository.storiesKey: _stories(),
          LocalSocialRepository.spacesKey: _spaces(),
          LocalSocialRepository.channelsKey: _channels(),
          LocalSocialRepository.spaceMessagesKey: _spaceMessages(),
          LocalSocialRepository.bitesKey: _bites(),
          LocalSocialRepository.eventsKey: _events(),
        };
    for (final MapEntry<String, List<Map<String, dynamic>>> e
        in content.entries) {
      await _store.write(e.key, <Map<String, dynamic>>[
        ..._store.readMaps(e.key),
        ...e.value,
      ]);
    }
  }

  // People from the built-in offline campus directory.
  static const String _aarav = 'student-aarav-patel';
  static const String _elena = 'student-elena-rostova';
  static const String _sarah = 'teacher-sarah-jenkins';
  static const String _chen = 'teacher-michael-chen';
  static const Map<String, String> _names = <String, String>{
    _aarav: 'Aarav Patel',
    _elena: 'Elena Rostova',
    _sarah: 'Prof. Sarah Jenkins',
    _chen: 'Dr. Michael Chen',
  };

  static CampusRole _roleOf(String id) =>
      id.startsWith('teacher') ? CampusRole.teacher : CampusRole.student;

  DateTime _ago({int days = 0, int hours = 0, int minutes = 0}) =>
      _now.subtract(Duration(days: days, hours: hours, minutes: minutes));

  /// A clock time some days from now.
  DateTime _on(int days, int hour, [int minute = 0]) =>
      DateTime(_now.year, _now.month, _now.day + days, hour, minute);

  Map<String, dynamic> _post(
    String id,
    String author,
    CommunityTopicCategory category,
    DateTime at, {
    String title = '',
    String body = '',
    Map<String, PostReaction> reactions = const <String, PostReaction>{},
    List<String> poll = const <String>[],
    Map<String, int> votes = const <String, int>{},
    String? repostOf,
    String? accepted,
    int comments = 0,
  }) => CommunityPostEntity(
    id: '${prefix}post-$id',
    authorId: author,
    authorName: _names[author]!,
    authorRole: _roleOf(author),
    category: category,
    title: title,
    body: body,
    tags: FeedRanking.extractTags('$title $body'),
    reactions: reactions.map(
      (String k, PostReaction v) => MapEntry<String, String>(k, v.dbValue),
    ),
    pollOptions: poll,
    pollVotes: votes,
    repostOfId: repostOf == null ? null : '${prefix}post-$repostOf',
    isRepost: repostOf != null,
    acceptedCommentId: accepted == null ? null : '${prefix}comment-$accepted',
    commentCount: comments,
    createdAt: at,
  ).toJson();

  List<Map<String, dynamic>> _posts() => <Map<String, dynamic>>[
    _post(
      'recursion',
      _aarav,
      CommunityTopicCategory.questions,
      _ago(hours: 2),
      title: 'How do I know when recursion is the right tool?',
      body:
          'I can trace recursive code, but in the exam I never see the recursive '
          'step on my own. What do you look for first? #algorithms #midterms',
      reactions: const <String, PostReaction>{
        _elena: PostReaction.like,
        _sarah: PostReaction.insightful,
      },
      accepted: 'recursion-1',
      comments: 3,
    ),
    _post(
      'library',
      _elena,
      CommunityTopicCategory.campusLife,
      _ago(hours: 5),
      body: 'Where do you actually get work done? #studyspots',
      poll: const <String>[
        'Library, silent floor',
        'Library café',
        'My room',
        'Empty lecture hall',
      ],
      votes: const <String, int>{_aarav: 1, _chen: 3},
      reactions: const <String, PostReaction>{_aarav: PostReaction.haha},
    ),
    _post(
      'office-hours',
      _sarah,
      CommunityTopicCategory.knowledge,
      _ago(hours: 9),
      title: 'What makes a good office-hours question',
      body:
          'Bring what you tried, where it stopped working, and what you expected '
          'instead. That is enough. You do not need to have understood the '
          'chapter first. #midterms #officehours',
      reactions: const <String, PostReaction>{
        _aarav: PostReaction.love,
        _elena: PostReaction.insightful,
        _chen: PostReaction.like,
      },
      comments: 1,
    ),
    _post(
      'quote',
      _elena,
      CommunityTopicCategory.knowledge,
      _ago(hours: 8),
      body: 'Saving this for the next time I talk myself out of going.',
      repostOf: 'office-hours',
      reactions: const <String, PostReaction>{_sarah: PostReaction.love},
    ),
    _post(
      'signals',
      _elena,
      CommunityTopicCategory.studyGroups,
      _ago(days: 1, hours: 3),
      title: 'Signals & Systems group, two seats left',
      body:
          'We meet twice a week and work through past papers out loud. Beginners '
          'welcome. Comment if you want in. #studygroup',
      reactions: const <String, PostReaction>{_aarav: PostReaction.like},
      comments: 1,
    ),
    _post(
      'internship',
      _chen,
      CommunityTopicCategory.careers,
      _ago(days: 2),
      title: 'Applying for summer internships: start with the short list',
      body:
          'Pick five places you would be happy to work at, and write to a person, '
          'not a portal. Happy to read a draft if you message me here. #careers',
      reactions: const <String, PostReaction>{
        _elena: PostReaction.love,
        _aarav: PostReaction.wow,
      },
    ),
  ];

  Map<String, dynamic> _comment(
    String id,
    String post,
    String author,
    String body,
    DateTime at, {
    String? parent,
    Map<String, int> votes = const <String, int>{},
  }) => CommunityCommentEntity(
    id: '${prefix}comment-$id',
    postId: '${prefix}post-$post',
    parentId: parent == null ? null : '${prefix}comment-$parent',
    authorId: author,
    authorName: _names[author]!,
    authorRole: _roleOf(author),
    body: body,
    votes: votes,
    createdAt: at,
  ).toJson();

  List<Map<String, dynamic>> _comments() => <Map<String, dynamic>>[
    _comment(
      'recursion-1',
      'recursion',
      _sarah,
      'Ask: "If someone handed me the answer for a smaller input, could I finish '
          'the job?" If yes, that is your recursive step. Then find the input so '
          'small that you already know the answer.',
      _ago(hours: 1, minutes: 40),
      votes: const <String, int>{_aarav: 1, _elena: 1, _chen: 1},
    ),
    _comment(
      'recursion-2',
      'recursion',
      _aarav,
      'That finally made merge sort click. Thank you!',
      _ago(hours: 1, minutes: 20),
      parent: 'recursion-1',
      votes: const <String, int>{_sarah: 1},
    ),
    _comment(
      'recursion-3',
      'recursion',
      _elena,
      'Trees helped me most. Almost every tree question is "do it for left, do it '
          'for right, combine".',
      _ago(minutes: 50),
      votes: const <String, int>{_aarav: 1},
    ),
    _comment(
      'office-1',
      'office-hours',
      _aarav,
      'I wish I had read this in first year.',
      _ago(hours: 7),
      votes: const <String, int>{_elena: 1},
    ),
    _comment(
      'signals-1',
      'signals',
      _aarav,
      'Count me in!',
      _ago(days: 1),
    ),
  ];

  List<Map<String, dynamic>> _conversations() => <Map<String, dynamic>>[
    ConversationEntity(
      id: '${prefix}chat-elena',
      participantOneId: myId,
      participantOneName: myName,
      participantTwoId: _elena,
      participantTwoName: _names[_elena]!,
      participantTwoStudentId: 'STU-3118',
      participantTwoDepartment: 'Electrical Engineering',
      lastMessagePreview: 'Same table as last time, near the window',
      lastMessageAt: _ago(minutes: 12),
      lastMessageSenderId: _elena,
      lastRead: <String, DateTime>{myId: _ago(minutes: 30)},
      updatedAt: _ago(minutes: 12),
    ).toJson(),
  ];

  List<Map<String, dynamic>> _messages() {
    Map<String, dynamic> message(
      String id,
      bool mine,
      String body,
      int minutesAgo, {
      Map<String, String> reactions = const <String, String>{},
      String? replyTo,
    }) => ChatMessageEntity(
      id: '${prefix}message-$id',
      conversationId: '${prefix}chat-elena',
      senderId: mine ? myId : _elena,
      senderName: mine ? myName : _names[_elena]!,
      senderStudentId: mine ? null : 'STU-3118',
      senderDepartment: mine ? null : 'Electrical Engineering',
      body: body,
      replyToId: replyTo == null ? null : '${prefix}message-$replyTo',
      reactions: reactions,
      createdAt: _ago(minutes: minutesAgo),
    ).toJson();

    return <Map<String, dynamic>>[
      message('1', false, 'Are you coming to the study group tonight?', 42),
      message(
        '2',
        true,
        'Yes! I will bring the 2024 past paper',
        38,
        reactions: const <String, String>{_elena: '🔥'},
      ),
      message(
        '3',
        false,
        'Perfect, question 4 still scares me',
        14,
        replyTo: '2',
      ),
      message('4', false, 'Same table as last time, near the window', 12),
    ];
  }

  Map<String, dynamic> _story(String id, String author, String body, int ink) {
    final DateTime at = _ago(hours: ink + 1);
    return StoryEntity(
      id: '${prefix}story-$id',
      authorId: author,
      authorName: _names[author]!,
      body: body,
      ink: ink,
      createdAt: at,
      expiresAt: at.add(StoryEntity.lifetime),
    ).toJson();
  }

  List<Map<String, dynamic>> _stories() => <Map<String, dynamic>>[
    _story('elena-1', _elena, 'Lab report: done. Sleep: pending.', 1),
    _story(
      'elena-2',
      _elena,
      'The library café has the good chairs back.',
      3,
    ),
    _story(
      'aarav-1',
      _aarav,
      'Day 6 of doing one algorithms problem before breakfast.',
      0,
    ),
    _story(
      'sarah-1',
      _sarah,
      'Extra office hour this Thursday at 4. Bring the hard ones.',
      2,
    ),
  ];

  List<Map<String, dynamic>> _spaces() => <Map<String, dynamic>>[
    SpaceEntity(
      id: '${prefix}space-algorithms',
      name: 'Algorithms 301',
      description: 'Problem sets, exam prep and calm explanations.',
      emoji: '🧠',
      ownerId: _sarah,
      ownerName: _names[_sarah]!,
      createdAt: _ago(days: 20),
      members: <String, String>{..._names, myId: myName},
    ).toJson(),
    SpaceEntity(
      id: '${prefix}space-robotics',
      name: 'Robotics Club',
      description: 'We build things that mostly work. New members welcome.',
      emoji: '🤖',
      ink: 1,
      ownerId: _elena,
      ownerName: _names[_elena]!,
      createdAt: _ago(days: 12),
      members: const <String, String>{
        _elena: 'Elena Rostova',
        _aarav: 'Aarav Patel',
      },
    ).toJson(),
  ];

  List<Map<String, dynamic>> _channels() => <Map<String, dynamic>>[
    for (final String space in const <String>['algorithms', 'robotics'])
      for (final (int, MapEntry<String, String>) c
          in SpaceChannelEntity.starters.entries.indexed)
        SpaceChannelEntity(
          id: '${prefix}channel-$space-${c.$2.key}',
          spaceId: '${prefix}space-$space',
          name: c.$2.key,
          topic: c.$2.value,
          position: c.$1,
        ).toJson(),
  ];

  List<Map<String, dynamic>> _spaceMessages() {
    Map<String, dynamic> message(
      String id,
      String channel,
      String author,
      String body,
      int minutesAgo, {
      Map<String, String> reactions = const <String, String>{},
    }) => ChatMessageEntity(
      id: '${prefix}channel-message-$id',
      conversationId: '${prefix}channel-$channel',
      senderId: author,
      senderName: _names[author]!,
      senderRole: _roleOf(author),
      body: body,
      reactions: reactions,
      createdAt: _ago(minutes: minutesAgo),
    ).toJson();

    return <Map<String, dynamic>>[
      message(
        '1',
        'algorithms-general',
        _sarah,
        'Welcome! Problem set 5 is up. It is shorter than it looks.',
        300,
        reactions: const <String, String>{_aarav: '🙌', _elena: '🙌'},
      ),
      message(
        '2',
        'algorithms-general',
        _aarav,
        'Is anyone starting it tonight?',
        120,
      ),
      message(
        '3',
        'algorithms-general',
        _elena,
        'Me, after dinner. Ping me here if you get stuck on part b.',
        110,
        reactions: const <String, String>{_aarav: '❤️'},
      ),
      message(
        '4',
        'algorithms-doubts',
        _aarav,
        'Why is building a heap O(n) and not O(n log n)?',
        95,
      ),
      message(
        '5',
        'algorithms-doubts',
        _chen,
        'Most nodes are near the bottom and barely move. Add up the work per '
            'level and it converges.',
        80,
        reactions: const <String, String>{_aarav: '💡'},
      ),
      message(
        '6',
        'robotics-general',
        _elena,
        'Demo night is on. Bring something that moves.',
        400,
      ),
    ];
  }

  List<Map<String, dynamic>> _bites() {
    Map<String, dynamic> bite(
      String id,
      String author,
      String subject,
      String hook,
      String reveal,
      int ink,
      List<String> likedBy,
    ) => BiteEntity(
      id: '${prefix}bite-$id',
      authorId: author,
      authorName: _names[author]!,
      subject: subject,
      hook: hook,
      reveal: reveal,
      ink: ink,
      likedBy: likedBy,
      createdAt: _ago(hours: ink * 5 + 1),
    ).toJson();

    return <Map<String, dynamic>>[
      bite(
        'binary-search',
        _aarav,
        'Algorithms',
        'You have 1,000,000 sorted names. How many looks do you need to find one?',
        'At most 20. Binary search halves the list every time, and halving a '
            'million twenty times leaves less than one.',
        0,
        const <String>[_elena, _sarah],
      ),
      bite(
        'testing-effect',
        _sarah,
        'Study skills',
        'Rereading your notes feels productive. Why does it work so badly?',
        'Because recognising is not remembering. Close the notes and write down '
            'what you can. The effort of recalling is what makes it stick.',
        1,
        const <String>[_aarav, _elena, _chen],
      ),
      bite(
        'opportunity-cost',
        _chen,
        'Economics',
        'A free concert ticket: what did it cost you?',
        'Whatever you would have done with the evening instead. That is '
            'opportunity cost: the value of the best alternative you gave up.',
        2,
        const <String>[_elena],
      ),
      bite(
        'capacitor',
        _elena,
        'Circuits',
        'Why can a camera flash hurt you after the battery is out?',
        'The capacitor is still charged. It stores energy in an electric field and '
            'can release all of it at once, long after the power is gone.',
        3,
        const <String>[_aarav],
      ),
      bite(
        'base-rate',
        _sarah,
        'Statistics',
        'A test is 99% accurate and you test positive. Are you 99% likely to be ill?',
        'Usually not. If only 1 in 1,000 people is ill, most positives are false '
            'alarms: about 10 false for every true one. Always ask for the base '
            'rate.',
        4,
        const <String>[_aarav, _chen],
      ),
    ];
  }

  List<Map<String, dynamic>> _events() {
    Map<String, dynamic> event(
      String id,
      String organizer,
      String title,
      String description,
      String location,
      EventCategory category,
      DateTime start,
      int hours,
      Map<String, RsvpStatus> rsvps,
    ) => CampusEventEntity(
      id: '${prefix}event-$id',
      organizerId: organizer,
      organizerName: _names[organizer]!,
      title: title,
      description: description,
      location: location,
      category: category,
      startsAt: start,
      endsAt: start.add(Duration(hours: hours)),
      rsvps: rsvps.map(
        (String k, RsvpStatus v) => MapEntry<String, String>(k, v.name),
      ),
    ).toJson();

    return <Map<String, dynamic>>[
      event(
        'review',
        _sarah,
        'Algorithms midterm review',
        'We go through last year\'s paper together. Vote on the questions you want '
            'to see in the Algorithms 301 space.',
        'Hall B, Science Building',
        EventCategory.academic,
        _on(1, 17),
        2,
        const <String, RsvpStatus>{
          _aarav: RsvpStatus.going,
          _elena: RsvpStatus.going,
        },
      ),
      event(
        'demo-night',
        _elena,
        'Robotics demo night',
        'Short demos, long snacks. No robot needed to come along.',
        'Makerspace, ground floor',
        EventCategory.social,
        _on(3, 18, 30),
        3,
        const <String, RsvpStatus>{
          _elena: RsvpStatus.going,
          _aarav: RsvpStatus.interested,
        },
      ),
      event(
        'cv-clinic',
        _chen,
        'CV clinic',
        'Fifteen minutes each, first come first served. Bring one printed page.',
        'Career Centre, room 12',
        EventCategory.career,
        _on(6, 13),
        2,
        const <String, RsvpStatus>{_elena: RsvpStatus.interested},
      ),
    ];
  }
}
