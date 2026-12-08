import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/utils/responsive_layout.dart';
import 'package:unisphere/core/utils/validators.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/core/widgets/unisphere_error_state.dart';
import 'package:unisphere/core/widgets/unisphere_text_field.dart';
import 'package:unisphere/features/community/domain/community_repository.dart';
import 'package:unisphere/features/community/domain/entities/community_entities.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:unisphere/shared/widgets/moderation_sheets.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';
import 'package:uuid/uuid.dart';

/// Module 9: Student Community hub with topic categories, search, bookmarks,
/// likes, comments, spam protection, reporting, and user blocking.
class CommunityScreen extends ConsumerStatefulWidget {
  const CommunityScreen({super.key});

  @override
  ConsumerState<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends ConsumerState<CommunityScreen> {
  final TextEditingController _searchController = TextEditingController();
  CommunityTopicCategory? _selectedCategory;
  bool _savedOnly = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _showCreatePostSheet() async {
    const Uuid uuid = Uuid();
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    final TextEditingController titleCtrl = TextEditingController();
    final TextEditingController bodyCtrl = TextEditingController();
    CommunityTopicCategory chosenCat = CommunityTopicCategory.questions;
    String? errorMsg;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheetCtx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setModalState) {
            final TextTheme textTheme = Theme.of(ctx).textTheme;
            final ColorScheme scheme = Theme.of(ctx).colorScheme;
            final double inset = MediaQuery.viewInsetsOf(ctx).bottom;

            return SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.xl + inset,
                ),
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        'Start Discussion',
                        style: textTheme.headlineSmall,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (errorMsg != null) ...<Widget>[
                        Text(
                          errorMsg!,
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.error,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      DropdownButtonFormField<CommunityTopicCategory>(
                        isExpanded: true,
                        initialValue: chosenCat,
                        items: CommunityTopicCategory.values.map((
                          CommunityTopicCategory c,
                        ) {
                          return DropdownMenuItem<CommunityTopicCategory>(
                            value: c,
                            child: Text(c.label),
                          );
                        }).toList(),
                        onChanged: (CommunityTopicCategory? v) {
                          if (v != null) {
                            setModalState(() => chosenCat = v);
                          }
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      UniSphereTextField(
                        label: 'Discussion Title',
                        controller: titleCtrl,
                        hintText: 'How do you prepare for Linear Algebra proofs?',
                        validator: (String? v) => Validators.requiredText(
                          v,
                          fieldName: 'Title',
                          minLength: 3,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      UniSphereTextField(
                        label: 'Details / Question',
                        controller: bodyCtrl,
                        hintText:
                            'Share context, study tips, or your question...',
                        maxLines: 5,
                        validator: (String? v) => Validators.requiredText(
                          v,
                          fieldName: 'Details',
                          minLength: 3,
                          maxLength: 5000,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      UniSphereButton(
                        label: 'Publish Post',
                        icon: Icons.send_rounded,
                        expand: true,
                        onPressed: () async {
                          if (!(formKey.currentState?.validate() ?? false)) {
                            return;
                          }
                          try {
                            final CommunityRepository repo = ref.read(
                              communityRepositoryProvider,
                            );
                            await ref
                                .read(communityPostsProvider.notifier)
                                .createPost(
                                  CommunityPostEntity(
                                    id: uuid.v4(),
                                    authorId: repo.activeUserId,
                                    authorName: repo.activeUserName,
                                    category: chosenCat,
                                    title: titleCtrl.text.trim(),
                                    body: bodyCtrl.text.trim(),
                                    createdAt: DateTime.now(),
                                  ),
                                );
                            if (ctx.mounted) {
                              Navigator.of(ctx).pop();
                            }
                          } catch (e) {
                            setModalState(() {
                              errorMsg = e is AppException
                                  ? e.message
                                  : e.toString();
                            });
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<CommunityPostEntity> posts =
        ref.watch(communityPostsProvider).value ??
        const <CommunityPostEntity>[];
    final String myUserId = ref.watch(communityRepositoryProvider).activeUserId;
    final TextTheme textTheme = Theme.of(context).textTheme;

    final String query = _searchController.text.trim().toLowerCase();
    final List<CommunityPostEntity> visible = posts.where((
      CommunityPostEntity p,
    ) {
      if (_savedOnly && !p.isSavedBy(myUserId)) {
        return false;
      }
      if (_selectedCategory != null && p.category != _selectedCategory) {
        return false;
      }
      if (query.isNotEmpty &&
          !p.title.toLowerCase().contains(query) &&
          !p.body.toLowerCase().contains(query)) {
        return false;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Student Community'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Messages',
            onPressed: () => context.push(AppRoutes.messages),
            icon: const Icon(Icons.chat_bubble_outline_rounded),
          ),
          IconButton(
            tooltip: 'Blocked Users',
            onPressed: () => ModerationSheets.showBlockedUsersSheet(context),
            icon: const Icon(Icons.shield_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: ResponsiveLayout.maxContentWidth,
            ),
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    AppSpacing.xs,
                  ),
                  child: Column(
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: UniSphereButton(
                              label: 'Skill Exchange',
                              icon: Icons.handshake_outlined,
                              variant: UniSphereButtonVariant.secondary,
                              onPressed: () =>
                                  context.push(AppRoutes.skillExchange),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: UniSphereButton(
                              label: 'Marketplace',
                              icon: Icons.storefront_outlined,
                              variant: UniSphereButtonVariant.outlined,
                              onPressed: () =>
                                  context.push(AppRoutes.marketplace),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextField(
                        controller: _searchController,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'Search student discussions...',
                          prefixIcon: Icon(Icons.search_rounded),
                        ),
                      ),
                    ],
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xxs,
                  ),
                  child: Row(
                    children: <Widget>[
                      ChoiceChip(
                        label: const Text('All Topics'),
                        selected: _selectedCategory == null && !_savedOnly,
                        onSelected: (_) => setState(() {
                          _selectedCategory = null;
                          _savedOnly = false;
                        }),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      FilterChip(
                        label: const Text('Saved'),
                        selected: _savedOnly,
                        onSelected: (bool val) =>
                            setState(() => _savedOnly = val),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      ...CommunityTopicCategory.values.map((
                        CommunityTopicCategory cat,
                      ) {
                        return Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.xs),
                          child: ChoiceChip(
                            label: Text(cat.label),
                            selected: _selectedCategory == cat,
                            onSelected: (_) => setState(
                              () => _selectedCategory =
                                  _selectedCategory == cat ? null : cat,
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                Expanded(
                  child: visible.isEmpty
                      ? Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            child: UniSphereEmptyState(
                              icon: Icons.forum_outlined,
                              title: posts.isEmpty
                                  ? 'Start the first discussion'
                                  : 'No discussions match your filter',
                              description:
                                  'Ask coursework questions, share study tips, and form peer study groups.',
                              actionLabel: 'Write a Post',
                              onAction: _showCreatePostSheet,
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.md,
                            AppSpacing.sm,
                            AppSpacing.md,
                            96,
                          ),
                          itemCount: visible.length,
                          itemBuilder: (BuildContext context, int index) {
                            final CommunityPostEntity post = visible[index];
                            final bool isMine = post.authorId == myUserId;
                            final bool liked = post.isLikedBy(myUserId);
                            final bool saved = post.isSavedBy(myUserId);

                            return Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.sm,
                              ),
                              child: UniSphereCard(
                                onTap: () => context.push(
                                  AppRoutes.communityPostPath(post.id),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        StatusBadge(
                                          label: post.category.label,
                                          color: AppColors.accentPurple,
                                          icon: post.category.icon,
                                        ),
                                        const Spacer(),
                                        PopupMenuButton<String>(
                                          onSelected: (String action) async {
                                            if (action == 'delete') {
                                              await ref
                                                  .read(
                                                    communityPostsProvider
                                                        .notifier,
                                                  )
                                                  .deletePost(post.id);
                                            } else if (action == 'report') {
                                              await ModerationSheets
                                                  .showReportSheet(
                                                    context,
                                                    ref,
                                                    targetType:
                                                        ReportTargetType.post,
                                                    targetId: post.id,
                                                    targetLabel: post.title,
                                                  );
                                            } else if (action == 'block') {
                                              await ref
                                                  .read(
                                                    blockedUsersProvider
                                                        .notifier,
                                                  )
                                                  .blockUser(
                                                    userId: post.authorId,
                                                    userName: post.authorName,
                                                  );
                                            }
                                          },
                                          itemBuilder: (_) =>
                                              <PopupMenuEntry<String>>[
                                                if (isMine)
                                                  const PopupMenuItem<String>(
                                                    value: 'delete',
                                                    child: Text('Delete Post'),
                                                  )
                                                else ...<
                                                  PopupMenuEntry<String>
                                                >[
                                                  const PopupMenuItem<String>(
                                                    value: 'report',
                                                    child: Text('Report Post'),
                                                  ),
                                                  const PopupMenuItem<String>(
                                                    value: 'block',
                                                    child: Text('Block Author'),
                                                  ),
                                                ],
                                              ],
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Text(
                                      post.title,
                                      style: textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      post.body,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.bodyMedium,
                                    ),
                                    const SizedBox(height: AppSpacing.sm),
                                    Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: Text(
                                            '${post.authorName} • ${DateTimeFormatter.formatShortDateTime(post.createdAt)}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.bodySmall,
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Like post',
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () => ref
                                              .read(
                                                communityPostsProvider.notifier,
                                              )
                                              .toggleLike(post.id),
                                          icon: Icon(
                                            liked
                                                ? Icons.favorite_rounded
                                                : Icons.favorite_border_rounded,
                                            size: 18,
                                            color: liked
                                                ? AppColors.error
                                                : null,
                                          ),
                                        ),
                                        Text(
                                          '${post.likeCount}',
                                          style: textTheme.bodySmall,
                                        ),
                                        const SizedBox(width: AppSpacing.xs),
                                        const Icon(
                                          Icons.mode_comment_outlined,
                                          size: 16,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${post.commentCount}',
                                          style: textTheme.bodySmall,
                                        ),
                                        IconButton(
                                          tooltip: 'Save post',
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () => ref
                                              .read(
                                                communityPostsProvider.notifier,
                                              )
                                              .toggleSave(post.id),
                                          icon: Icon(
                                            saved
                                                ? Icons.bookmark_rounded
                                                : Icons.bookmark_border_rounded,
                                            size: 18,
                                            color: saved
                                                ? AppColors.primaryIndigo
                                                : null,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreatePostSheet,
        icon: const Icon(Icons.edit_outlined),
        label: const Text('New Post'),
      ),
    );
  }
}

/// Discussion detail screen displaying full post content and threaded comments.
class PostDetailScreen extends ConsumerStatefulWidget {
  const PostDetailScreen({
    required this.postId,
    super.key,
  });

  final String postId;

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  static const Uuid _uuid = Uuid();
  final TextEditingController _commentController = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submitComment() async {
    final String body = _commentController.text.trim();
    if (body.isEmpty || _sending) {
      return;
    }
    setState(() => _sending = true);
    try {
      final CommunityRepository repo = ref.read(communityRepositoryProvider);
      await repo.addComment(
        CommunityCommentEntity(
          id: _uuid.v4(),
          postId: widget.postId,
          authorId: repo.activeUserId,
          authorName: repo.activeUserName,
          body: body,
          createdAt: DateTime.now(),
        ),
      );
      _commentController.clear();
      ref.invalidate(postCommentsProvider(widget.postId));
      ref.invalidate(communityPostsProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e is AppException ? e.message : e.toString()),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<CommunityPostEntity> posts =
        ref.watch(communityPostsProvider).value ??
        const <CommunityPostEntity>[];
    CommunityPostEntity? post;
    for (final CommunityPostEntity p in posts) {
      if (p.id == widget.postId) {
        post = p;
        break;
      }
    }

    if (post == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Discussion')),
        body: UniSphereErrorState(
          title: 'Discussion not found',
          message: 'This post may have been removed or hidden.',
          onRetry: () => context.pop(),
        ),
      );
    }

    final CommunityPostEntity activePost = post;
    final List<CommunityCommentEntity> comments =
        ref.watch(postCommentsProvider(widget.postId)).value ??
        const <CommunityCommentEntity>[];
    final String myId = ref.watch(communityRepositoryProvider).activeUserId;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Discussion Thread')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              children: <Widget>[
                Expanded(
                  child: ListView(
                    padding: ResponsiveLayout.horizontalPagePadding(context)
                        .add(
                          const EdgeInsets.symmetric(vertical: AppSpacing.md),
                        ),
                    children: <Widget>[
                      UniSphereCard(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            StatusBadge(
                              label: activePost.category.label,
                              color: AppColors.accentPurple,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              activePost.title,
                              style: textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${activePost.authorName} • ${DateTimeFormatter.formatShortDateTime(activePost.createdAt)}',
                              style: textTheme.bodySmall,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(activePost.body, style: textTheme.bodyLarge),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'Comments (${comments.length})',
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (comments.isEmpty)
                        Text(
                          'No comments yet. Share a helpful reply below!',
                          style: textTheme.bodyMedium,
                        )
                      else
                        ...comments.map((CommunityCommentEntity c) {
                          return Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.xs,
                            ),
                            child: UniSphereCard(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          '${c.authorName} • ${DateTimeFormatter.formatShortDateTime(c.createdAt)}',
                                          style: textTheme.labelMedium,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(c.body, style: textTheme.bodyMedium),
                                      ],
                                    ),
                                  ),
                                  if (c.authorId == myId)
                                    IconButton(
                                      tooltip: 'Delete comment',
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () async {
                                        await ref
                                            .read(communityRepositoryProvider)
                                            .deleteComment(
                                              postId: widget.postId,
                                              commentId: c.id,
                                            );
                                        ref.invalidate(
                                          postCommentsProvider(widget.postId),
                                        );
                                        ref.invalidate(communityPostsProvider);
                                      },
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: _commentController,
                          decoration: const InputDecoration(
                            hintText: 'Write a helpful comment...',
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      IconButton.filled(
                        tooltip: 'Post comment',
                        onPressed: _sending ? null : _submitComment,
                        icon: const Icon(Icons.send_rounded),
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
