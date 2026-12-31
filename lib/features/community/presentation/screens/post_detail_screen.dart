import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:unisphere/app/frame/app_frame.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/ui_feedback.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_error_state.dart';
import 'package:unisphere/features/community/domain/community_repository.dart';
import 'package:unisphere/features/community/domain/entities/community_entities.dart';
import 'package:unisphere/features/community/domain/feed_ranking.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/community/presentation/widgets/post_byline.dart';
import 'package:unisphere/features/community/presentation/widgets/post_tile.dart';
import 'package:unisphere/features/community/presentation/widgets/rich_post_text.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:unisphere/shared/widgets/moderation_sheets.dart';
import 'package:uuid/uuid.dart';

/// A post with its threaded, votable comments. The asker of a question can
/// mark the best answer.
class PostDetailScreen extends ConsumerStatefulWidget {
  const PostDetailScreen({required this.postId, super.key});

  final String postId;

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  final TextEditingController _commentController = TextEditingController();
  final FocusNode _focus = FocusNode();
  CommunityCommentEntity? _replyTo;
  bool _sending = false;

  @override
  void dispose() {
    _commentController.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _reload() {
    ref.invalidate(postCommentsProvider(widget.postId));
    ref.invalidate(communityPostsProvider);
  }

  Future<void> _submitComment() async {
    final String body = _commentController.text.trim();
    if (body.isEmpty || _sending) {
      return;
    }
    setState(() => _sending = true);
    final CommunityRepository repo = ref.read(communityRepositoryProvider);
    final bool sent = await guardUi(
      context,
      () => repo.addComment(
        CommunityCommentEntity(
          id: const Uuid().v4(),
          postId: widget.postId,
          parentId: _replyTo?.id,
          authorId: repo.activeUserId,
          authorName: repo.activeUserName,
          authorRole: repo.activeUserRole,
          body: body,
          createdAt: DateTime.now(),
        ),
      ),
    );
    if (!mounted) {
      return;
    }
    if (sent) {
      _commentController.clear();
      _reload();
    }
    setState(() {
      _sending = false;
      if (sent) {
        _replyTo = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<CommunityPostEntity?> value = ref.watch(
      postByIdProvider(widget.postId),
    );
    final CommunityPostEntity? post = value.value;
    final Widget? leading = appBarFallbackLeading(context, AppRoutes.community);

    if (post == null) {
      return Scaffold(
        appBar: AppBar(leading: leading, title: const Text('Post')),
        body: value.isLoading
            ? const Center(child: CircularProgressIndicator())
            : UniSphereErrorState(
                title: 'This post is not available',
                message: 'It may have been deleted or hidden.',
                retryLabel: 'Back to community',
                onRetry: () => context.go(AppRoutes.community),
              ),
      );
    }

    final TextTheme text = Theme.of(context).textTheme;
    final List<ThreadedComment> thread = FeedRanking.thread(
      ref.watch(postCommentsProvider(widget.postId)).value ??
          const <CommunityCommentEntity>[],
      acceptedId: post.acceptedCommentId,
    );

    return Scaffold(
      appBar: AppBar(leading: leading, title: const Text('Post')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              children: <Widget>[
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    children: <Widget>[
                      UniSphereCard(
                        padding: EdgeInsets.zero,
                        child: PostTile(post, expanded: true),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 20, 4, 4),
                        child: Text(
                          switch (thread.length) {
                            0 when post.isQuestion => 'No answers yet',
                            0 => 'No comments yet',
                            1 => '1 comment',
                            final int n => '$n comments',
                          },
                          style: text.titleLarge,
                        ),
                      ),
                      if (thread.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            post.isQuestion
                                ? 'Know something about this? Even a hint helps.'
                                : 'Be the first to say something.',
                            style: text.bodyMedium,
                          ),
                        ),
                      for (final ThreadedComment t in thread)
                        _CommentTile(
                          t,
                          post: post,
                          key: ValueKey<String>(t.comment.id),
                          onChanged: _reload,
                          onReply: () {
                            setState(() => _replyTo = t.comment);
                            _focus.requestFocus();
                          },
                        ),
                    ],
                  ),
                ),
                if (_replyTo != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 8, 0),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'Replying to ${_replyTo!.authorName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Cancel reply',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(() => _replyTo = null),
                          icon: const Icon(Icons.close_rounded, size: 18),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: _commentController,
                          focusNode: _focus,
                          minLines: 1,
                          maxLines: 5,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: InputDecoration(
                            hintText: post.isQuestion
                                ? 'Write a helpful answer'
                                : 'Write a comment',
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          foregroundColor: Theme.of(context).colorScheme.onPrimary,
                        ),
                        tooltip: 'Post comment',
                        onPressed: _sending ? null : _submitComment,
                        icon: const Icon(Icons.arrow_upward_rounded),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CommentTile extends ConsumerWidget {
  const _CommentTile(
    this.item, {
    required this.post,
    required this.onReply,
    required this.onChanged,
    super.key,
  });

  /// Deeper replies stop moving right, so phones keep a readable line length.
  static const int _maxIndent = 4;

  final ThreadedComment item;
  final CommunityPostEntity post;
  final VoidCallback onReply;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final CommunityRepository repo = ref.watch(communityRepositoryProvider);
    final CommunityCommentEntity c = item.comment;
    final int myVote = c.voteOf(repo.activeUserId);
    final bool accepted = post.acceptedCommentId == c.id;
    final bool canAccept =
        post.isQuestion &&
        post.authorId == repo.activeUserId &&
        c.authorId != repo.activeUserId;

    Future<void> run(Future<void> Function() action) async {
      if (await guardUi(context, action)) {
        onChanged();
      }
    }

    Widget vote(int value, IconData icon, String label) => IconButton(
      tooltip: label,
      isSelected: myVote == value,
      visualDensity: VisualDensity.compact,
      iconSize: 20,
      color: myVote == value ? AppColors.coral : scheme.onSurfaceVariant,
      onPressed: () =>
          run(() => repo.voteOnComment(c.id, myVote == value ? 0 : value)),
      icon: Icon(icon),
    );

    return Padding(
      padding: EdgeInsets.only(left: 14.0 * item.depth.clamp(0, _maxIndent)),
      child: Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.fromLTRB(12, 2, 0, 0),
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              width: accepted ? 3 : 1.5,
              color: accepted ? AppColors.marker : scheme.outline,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (accepted)
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: AnsweredMark(label: 'Best answer'),
              ),
            PostByline(
              id: c.id,
              authorId: c.authorId,
              authorName: c.authorName,
              authorRole: c.authorRole,
              createdAt: c.createdAt,
              detail: c.authorId == post.authorId ? 'Author' : null,
              avatarRadius: 14,
            ),
            const SizedBox(height: 4),
            RichPostText(c.body, style: theme.textTheme.bodyLarge),
            Transform.translate(
              offset: const Offset(-10, 0),
              child: Row(
                children: <Widget>[
                  vote(1, Icons.arrow_upward_rounded, 'Vote up'),
                  Text('${c.score}', style: theme.textTheme.labelLarge),
                  vote(-1, Icons.arrow_downward_rounded, 'Vote down'),
                  TextButton(onPressed: onReply, child: const Text('Reply')),
                  if (canAccept)
                    Flexible(
                      child: TextButton(
                        onPressed: () => guardUi(
                          context,
                          () => ref
                              .read(communityPostsProvider.notifier)
                              .acceptAnswer(post.id, accepted ? null : c.id),
                        ),
                        child: Text(
                          accepted ? 'Unmark' : 'Mark as best',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  const Spacer(),
                  PopupMenuButton<VoidCallback>(
                    tooltip: 'Comment options',
                    iconSize: 18,
                    icon: const Icon(Icons.more_horiz_rounded),
                    onSelected: (VoidCallback action) => action(),
                    itemBuilder: (_) => <PopupMenuEntry<VoidCallback>>[
                      if (c.authorId == repo.activeUserId)
                        PopupMenuItem<VoidCallback>(
                          value: () => run(
                            () => repo.deleteComment(
                              postId: post.id,
                              commentId: c.id,
                            ),
                          ),
                          child: const Text('Delete comment'),
                        )
                      else
                        PopupMenuItem<VoidCallback>(
                          value: () => ModerationSheets.showReportSheet(
                            context,
                            ref,
                            targetType: ReportTargetType.comment,
                            targetId: c.id,
                            targetLabel: c.body,
                          ),
                          child: const Text('Report comment'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
