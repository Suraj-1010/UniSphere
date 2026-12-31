import 'package:flutter_test/flutter_test.dart';
import 'package:unisphere/features/community/domain/entities/community_entities.dart';
import 'package:unisphere/features/community/domain/feed_ranking.dart';
import 'package:unisphere/features/share/share_links.dart';

final DateTime _now = DateTime(2026, 12, 20, 12);

CommunityPostEntity _post(
  String id, {
  int hoursAgo = 0,
  Map<String, PostReaction> reactions = const <String, PostReaction>{},
  List<String> tags = const <String>[],
  List<String> poll = const <String>[],
}) => CommunityPostEntity(
  id: id,
  authorId: 'author',
  authorName: 'Author',
  category: CommunityTopicCategory.values.first,
  title: id,
  body: 'body',
  reactions: reactions.map(
    (String user, PostReaction r) =>
        MapEntry<String, String>(user, r.dbValue),
  ),
  tags: tags,
  pollOptions: poll,
  createdAt: _now.subtract(Duration(hours: hoursAgo)),
);

CommunityCommentEntity _comment(
  String id, {
  String? parent,
  int minute = 0,
  Map<String, int> votes = const <String, int>{},
}) => CommunityCommentEntity(
  id: id,
  postId: 'p',
  parentId: parent,
  authorId: 'someone',
  authorName: 'Someone',
  body: id,
  votes: votes,
  createdAt: _now.add(Duration(minutes: minute)),
);

void main() {
  test('one person has one reaction, and null removes it', () {
    final CommunityPostEntity liked = _post(
      'a',
    ).withReaction('me', PostReaction.like);
    final CommunityPostEntity loved = liked.withReaction(
      'me',
      PostReaction.love,
    );
    expect(loved.likeCount, 1);
    expect(loved.reactionOf('me'), PostReaction.love);
    expect(loved.withReaction('me', null).likeCount, 0);
  });

  test('a poll vote can be moved but not doubled', () {
    final CommunityPostEntity voted = _post(
      'a',
      poll: <String>['Mon', 'Tue'],
    ).withVote('me', 0).withVote('me', 1);
    expect(voted.votesFor(0), 0);
    expect(voted.votesFor(1), 1);
  });

  test('posts survive a round trip through storage', () {
    final CommunityPostEntity original = _post(
      'a',
      poll: <String>['x', 'y'],
      tags: <String>['exams'],
      reactions: <String, PostReaction>{'u': PostReaction.haha},
    ).withVote('u', 1);
    final CommunityPostEntity back = CommunityPostEntity.fromJson(
      original.toJson(),
    );
    expect(back.toJson(), original.toJson());
  });

  test('likes from version 1.0 become reactions', () {
    final Map<String, dynamic> old = _post('a').toJson()
      ..remove('reactions')
      ..['liked_by_user_ids'] = <String>['u1', 'u2'];
    expect(CommunityPostEntity.fromJson(old).likeCount, 2);
  });

  test('hot favours fresh over old, top favours most liked', () {
    final CommunityPostEntity old = _post(
      'old',
      hoursAgo: 24 * 14,
      reactions: <String, PostReaction>{
        for (int i = 0; i < 5; i++) 'u$i': PostReaction.like,
      },
    );
    final CommunityPostEntity fresh = _post(
      'fresh',
      reactions: <String, PostReaction>{'u': PostReaction.like},
    );
    List<String> order(FeedSort sort) => FeedRanking.sort(
      <CommunityPostEntity>[old, fresh],
      sort,
    ).map((CommunityPostEntity p) => p.id).toList();
    expect(order(FeedSort.hot), <String>['fresh', 'old']);
    expect(order(FeedSort.newest), <String>['fresh', 'old']);
    expect(order(FeedSort.top), <String>['old', 'fresh']);
  });

  test('hashtags are found once, lower-cased', () {
    expect(
      FeedRanking.extractTags('Notes for #Physics and #physics #exam_prep'),
      <String>['physics', 'exam_prep'],
    );
  });

  test('a post without comments has an empty thread', () {
    expect(FeedRanking.thread(const <CommunityCommentEntity>[]), isEmpty);
  });

  test('threads nest replies, best answer first, nothing lost', () {
    final List<ThreadedComment> thread = FeedRanking.thread(
      <CommunityCommentEntity>[
        _comment('popular', votes: <String, int>{'a': 1, 'b': 1}),
        _comment('accepted', minute: 1),
        _comment('reply', parent: 'accepted', minute: 2),
        _comment('orphan', parent: 'deleted', minute: 3),
      ],
      acceptedId: 'accepted',
    );
    expect(thread.length, 4);
    expect(thread[0].comment.id, 'accepted');
    expect(thread[1].comment.id, 'reply');
    expect(thread[1].depth, 1);
    expect(
      thread.singleWhere((ThreadedComment t) => t.comment.id == 'orphan').depth,
      0,
    );
  });

  test('share links keep the host and use the app route', () {
    expect(
      ShareLinks.build(
        '/community/post/42',
        base: Uri.parse('https://uni.example/'),
      ).toString(),
      'https://uni.example/#/community/post/42',
    );
  });
}
