import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:unisphere/app/frame/app_frame.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/ui_feedback.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_error_state.dart';
import 'package:unisphere/features/community/domain/community_repository.dart';
import 'package:unisphere/features/community/domain/entities/community_entities.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/community/presentation/widgets/campus_identity.dart';
import 'package:unisphere/features/community/presentation/widgets/post_tile.dart';
import 'package:unisphere/features/social/presentation/open_direct_chat.dart';
import 'package:unisphere/features/social/presentation/providers/social_providers.dart';
import 'package:unisphere/features/social/presentation/widgets/follow_button.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:unisphere/shared/widgets/moderation_sheets.dart';
import 'package:unisphere/shared/widgets/person_avatar.dart';

/// Someone's public page: who they are, follow, message, and their posts.
class PersonScreen extends ConsumerWidget {
  const PersonScreen({required this.userId, super.key});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CommunityRepository me = ref.watch(communityRepositoryProvider);
    final bool isMe = userId == me.activeUserId;
    final AsyncValue<List<CampusDirectoryMember>> directory = ref.watch(
      campusDirectoryProvider,
    );
    final AsyncValue<List<CommunityPostEntity>> allPosts = ref.watch(
      communityPostsProvider,
    );
    final CampusDirectoryMember? member =
        (directory.value ?? const <CampusDirectoryMember>[])
            .where((CampusDirectoryMember m) => m.userId == userId)
            .firstOrNull;
    final List<CommunityPostEntity> posts =
        (allPosts.value ?? const <CommunityPostEntity>[])
            .where((CommunityPostEntity p) => p.authorId == userId)
            .toList();
    final Widget? leading = appBarFallbackLeading(context, AppRoutes.community);

    // The directory knows most people; a post is enough to show the rest.
    final String? name = isMe
        ? me.activeUserName
        : member?.displayName ?? posts.firstOrNull?.authorName;
    if (name == null) {
      return Scaffold(
        appBar: AppBar(leading: leading, title: const Text('Profile')),
        body: directory.isLoading || allPosts.isLoading
            ? const Center(child: CircularProgressIndicator())
            : UniSphereErrorState(
                title: 'This profile is not available',
                message: 'They may have left, or you may have blocked them.',
                retryLabel: 'Back to community',
                onRetry: () => context.go(AppRoutes.community),
              ),
      );
    }
    final CampusRole role = isMe
        ? me.activeUserRole
        : member?.role ?? posts.firstOrNull?.authorRole ?? CampusRole.student;
    final TextTheme text = Theme.of(context).textTheme;
    final int? followers = ref.watch(followerCountProvider(userId)).value;

    return Scaffold(
      appBar: AppBar(
        leading: leading,
        title: const Text('Profile'),
        actions: <Widget>[
          if (!isMe)
            PopupMenuButton<VoidCallback>(
              tooltip: 'More',
              onSelected: (VoidCallback action) => action(),
              itemBuilder: (_) => <PopupMenuEntry<VoidCallback>>[
                PopupMenuItem<VoidCallback>(
                  value: () => ModerationSheets.showReportSheet(
                    context,
                    ref,
                    targetType: ReportTargetType.user,
                    targetId: userId,
                    targetLabel: name,
                  ),
                  child: const Text('Report'),
                ),
                PopupMenuItem<VoidCallback>(
                  value: () async {
                    final GoRouter router = GoRouter.of(context);
                    if (await guardUi(
                      context,
                      () => ref
                          .read(blockedUsersProvider.notifier)
                          .blockUser(userId: userId, userName: name),
                      success: '$name is blocked',
                    )) {
                      router.go(AppRoutes.community);
                    }
                  },
                  child: const Text('Block'),
                ),
              ],
            ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 40),
              children: <Widget>[
                Center(
                  child: PersonAvatar(userId: userId, name: name, radius: 46),
                ),
                const SizedBox(height: 12),
                Text(
                  name,
                  textAlign: TextAlign.center,
                  style: text.headlineMedium,
                ),
                const SizedBox(height: 6),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: <Widget>[
                    CampusRoleBadge(role: role),
                    if (role.isStudent && member?.department != null)
                      Text(member!.department!, style: text.bodyMedium),
                    if (member?.universityName != null)
                      Text(member!.universityName!, style: text.bodyMedium),
                  ],
                ),
                if (member?.bio?.trim().isNotEmpty ?? false) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    member!.bio!,
                    textAlign: TextAlign.center,
                    style: text.bodyLarge,
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  <String>[
                    if (followers != null)
                      followers == 1 ? '1 follower' : '$followers followers',
                    posts.length == 1 ? '1 post' : '${posts.length} posts',
                  ].join(' · '),
                  textAlign: TextAlign.center,
                  style: text.titleSmall,
                ),
                const SizedBox(height: AppSpacing.md),
                if (isMe)
                  Center(
                    child: OutlinedButton(
                      onPressed: () => context.push(AppRoutes.profileEdit),
                      child: const Text('Edit profile'),
                    ),
                  )
                else
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      FollowButton(userId: userId),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: () => messagePerson(
                          context,
                          ref,
                          userId: userId,
                          name: name,
                          role: role,
                        ),
                        icon: const Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 18,
                        ),
                        label: const Text('Message'),
                      ),
                    ],
                  ),
                const SizedBox(height: AppSpacing.lg),
                if (posts.isEmpty)
                  Text(
                    isMe
                        ? 'Your posts will show up here.'
                        : 'No posts yet.',
                    textAlign: TextAlign.center,
                    style: text.bodyMedium,
                  ),
                for (final CommunityPostEntity p in posts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: UniSphereCard(
                      padding: EdgeInsets.zero,
                      child: PostTile(p, key: ValueKey<String>(p.id)),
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
