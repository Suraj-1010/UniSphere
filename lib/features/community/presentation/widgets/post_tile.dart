import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/ui_feedback.dart';
import 'package:unisphere/features/community/domain/entities/community_entities.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/community/presentation/widgets/photo_grid.dart';
import 'package:unisphere/features/community/presentation/widgets/poll_view.dart';
import 'package:unisphere/features/community/presentation/widgets/post_byline.dart';
import 'package:unisphere/features/community/presentation/widgets/quoted_post.dart';
import 'package:unisphere/features/community/presentation/widgets/reaction_button.dart';
import 'package:unisphere/features/community/presentation/widgets/rich_post_text.dart';
import 'package:unisphere/features/share/share_sheet.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:unisphere/shared/widgets/moderation_sheets.dart';

/// A post, both in the feed and ([expanded]) at the top of its own page.
///
/// Tap to open, double-tap its photos to like. Double-tap is limited to photos
/// because listening for it would delay every other button in the post.
class PostTile extends ConsumerStatefulWidget {
  const PostTile(this.post, {this.expanded = false, super.key});

  final CommunityPostEntity post;
  final bool expanded;

  @override
  ConsumerState<PostTile> createState() => _PostTileState();
}

class _PostTileState extends ConsumerState<PostTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _heart = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );

  @override
  void dispose() {
    _heart.dispose();
    super.dispose();
  }

  Future<void> _doubleTapLike() async {
    final String me = ref.read(communityRepositoryProvider).activeUserId;
    if (!MediaQuery.disableAnimationsOf(context)) {
      _heart.forward(from: 0).ignore();
    }
    // Double-tap only ever likes; it never takes a reaction away.
    if (widget.post.isLikedBy(me)) {
      return;
    }
    await guardUi(
      context,
      () => ref
          .read(communityPostsProvider.notifier)
          .react(widget.post, PostReaction.like),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CommunityPostEntity post = widget.post;
    final ThemeData theme = Theme.of(context);
    final bool expanded = widget.expanded;

    return InkWell(
      onTap: expanded
          ? null
          : () => context.push(AppRoutes.communityPostPath(post.id)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.xs,
          6,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (post.isRepost)
              Padding(
                padding: const EdgeInsets.only(bottom: 6, left: 2),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.repeat_rounded,
                      size: 15,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      post.isPlainRepost ? 'Repost' : 'Quote',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            Row(
              children: <Widget>[
                Expanded(
                  child: PostByline(
                    id: post.id,
                    authorId: post.authorId,
                    authorName: post.authorName,
                    authorRole: post.authorRole,
                    createdAt: post.createdAt,
                    detail: post.isPlainRepost
                        ? null
                        : post.category.shortLabel,
                  ),
                ),
                _PostMenu(post),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  if (post.title.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        post.title,
                        style: expanded
                            ? theme.textTheme.headlineSmall
                            : theme.textTheme.titleLarge,
                      ),
                    ),
                  if (post.body.isNotEmpty)
                    RichPostText(
                      post.body,
                      maxLines: expanded ? null : 6,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontSize: expanded ? null : 15,
                      ),
                    ),
                  if (post.photoUrls.isNotEmpty) ...<Widget>[
                    const SizedBox(height: AppSpacing.sm),
                    Stack(
                      alignment: Alignment.center,
                      children: <Widget>[
                        PhotoGrid(post.photoUrls, onDoubleTap: _doubleTapLike),
                        IgnorePointer(
                          child: FadeTransition(
                            opacity: TweenSequence<double>(
                              <TweenSequenceItem<double>>[
                                TweenSequenceItem<double>(
                                  tween: Tween<double>(begin: 0, end: 1),
                                  weight: 20,
                                ),
                                TweenSequenceItem<double>(
                                  tween: ConstantTween<double>(1),
                                  weight: 45,
                                ),
                                TweenSequenceItem<double>(
                                  tween: Tween<double>(begin: 1, end: 0),
                                  weight: 35,
                                ),
                              ],
                            ).animate(_heart),
                            child: ScaleTransition(
                              scale: CurvedAnimation(
                                parent: _heart,
                                curve: const Interval(
                                  0,
                                  0.5,
                                  curve: Curves.easeOutBack,
                                ),
                              ),
                              child: const Icon(
                                Icons.favorite_rounded,
                                size: 88,
                                color: AppColors.coral,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (post.hasPoll) ...<Widget>[
                    const SizedBox(height: AppSpacing.sm),
                    PollView(post),
                  ],
                  if (post.isRepost) ...<Widget>[
                    const SizedBox(height: AppSpacing.xs),
                    QuotedPost(post.repostOfId),
                  ],
                  if (post.isQuestion && post.acceptedCommentId != null)
                    const Padding(
                      padding: EdgeInsets.only(top: AppSpacing.sm),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: AnsweredMark(),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            PostActions(post, opensPost: !expanded),
          ],
        ),
      ),
    );
  }
}

/// Highlighter tag on questions whose asker picked a best answer.
class AnsweredMark extends StatelessWidget {
  const AnsweredMark({this.label = 'Answered', super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(7, 3, 10, 3),
      decoration: BoxDecoration(
        color: AppColors.marker,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.check_rounded, size: 15, color: AppColors.onMarker),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: AppColors.onMarker),
          ),
        ],
      ),
    );
  }
}

/// React, comment, share and save.
class PostActions extends ConsumerWidget {
  const PostActions(this.post, {this.opensPost = true, super.key});

  final CommunityPostEntity post;
  final bool opensPost;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool saved = post.isSavedBy(
      ref.watch(communityRepositoryProvider).activeUserId,
    );
    Icon icon(IconData data) =>
        Icon(data, size: 20, color: scheme.onSurfaceVariant);

    return Transform.translate(
      // Line the first icon up with the text above it.
      offset: const Offset(-9, 0),
      child: Row(
        children: <Widget>[
          ReactionButton(post),
          if (post.reactions.length > 1)
            ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Text(
                  post.topReactions.map((PostReaction r) => r.emoji).join(),
                  style: const TextStyle(fontSize: 13, letterSpacing: 1),
                ),
              ),
            ),
          PostAction(
            tooltip: 'Comments',
            count: post.commentCount,
            icon: icon(Icons.mode_comment_outlined),
            onTap: opensPost
                ? () => context.push(AppRoutes.communityPostPath(post.id))
                : null,
          ),
          PostAction(
            tooltip: 'Share post',
            icon: icon(Icons.send_outlined),
            onTap: () => showShareSheet(context, ShareContent.post(post)),
          ),
          const Spacer(),
          PostAction(
            tooltip: saved ? 'Remove from saved' : 'Save post',
            icon: Icon(
              saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              size: 20,
              color: saved ? scheme.primary : scheme.onSurfaceVariant,
            ),
            onTap: () => guardUi(
              context,
              () =>
                  ref.read(communityPostsProvider.notifier).toggleSave(post.id),
            ),
          ),
        ],
      ),
    );
  }
}

class _PostMenu extends ConsumerWidget {
  const _PostMenu(this.post);

  final CommunityPostEntity post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool isMine =
        post.authorId == ref.watch(communityRepositoryProvider).activeUserId;
    return PopupMenuButton<VoidCallback>(
      tooltip: 'Post options',
      icon: const Icon(Icons.more_horiz_rounded),
      onSelected: (VoidCallback action) => action(),
      itemBuilder: (_) => <PopupMenuEntry<VoidCallback>>[
        if (isMine)
          PopupMenuItem<VoidCallback>(
            value: () async {
              final GoRouter router = GoRouter.of(context);
              final bool onOwnPage = router.state.uri.path.contains(post.id);
              final bool deleted = await guardUi(
                context,
                () => ref
                    .read(communityPostsProvider.notifier)
                    .deletePost(post.id),
                success: 'Post deleted',
              );
              if (deleted && onOwnPage && router.canPop()) {
                router.pop();
              }
            },
            child: const Text('Delete post'),
          )
        else ...<PopupMenuEntry<VoidCallback>>[
          PopupMenuItem<VoidCallback>(
            value: () => ModerationSheets.showReportSheet(
              context,
              ref,
              targetType: ReportTargetType.post,
              targetId: post.id,
              targetLabel: post.headline,
            ),
            child: const Text('Report post'),
          ),
          PopupMenuItem<VoidCallback>(
            value: () => guardUi(
              context,
              () => ref
                  .read(blockedUsersProvider.notifier)
                  .blockUser(userId: post.authorId, userName: post.authorName),
              success: '${post.authorName} is blocked',
            ),
            child: Text('Block ${post.authorName}'),
          ),
        ],
      ],
    );
  }
}
