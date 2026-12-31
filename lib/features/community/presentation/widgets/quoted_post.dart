import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/features/community/domain/entities/community_entities.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/shared/widgets/person_avatar.dart';
import 'package:unisphere/shared/widgets/social_image.dart';

/// Compact preview of another post, inside a repost or a chat message.
class QuotedPost extends ConsumerWidget {
  const QuotedPost(this.postId, {this.onTapEnabled = true, super.key});

  /// Null when the original was deleted.
  final String? postId;
  final bool onTapEnabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final AsyncValue<CommunityPostEntity?> value = postId == null
        ? const AsyncData<CommunityPostEntity?>(null)
        : ref.watch(postByIdProvider(postId!));
    final CommunityPostEntity? post = value.value;

    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: BorderSide(color: theme.colorScheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: post == null || !onTapEnabled
            ? null
            : () => context.push(AppRoutes.communityPostPath(post.id)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: post == null
              ? Text(
                  value.isLoading
                      ? 'Loading post…'
                      : 'This post is no longer available.',
                  style: theme.textTheme.bodyMedium,
                )
              : _content(theme, post),
        ),
      ),
    );
  }

  Widget _content(ThemeData theme, CommunityPostEntity post) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  PersonAvatar(
                    userId: post.authorId,
                    name: post.authorName,
                    radius: 10,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '${post.authorName} · ${DateTimeFormatter.timeAgo(post.createdAt)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (post.title.isNotEmpty)
                Text(
                  post.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
              if (post.body.isNotEmpty)
                Text(
                  post.body,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              if (post.hasPoll)
                Text('Poll', style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        if (post.photoUrls.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 10),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SocialImage(post.photoUrls.first, width: 64, height: 64),
            ),
          ),
      ],
    );
  }
}
