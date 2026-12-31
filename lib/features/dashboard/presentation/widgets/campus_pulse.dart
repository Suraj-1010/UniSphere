import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/features/community/domain/entities/community_entities.dart';
import 'package:unisphere/features/community/domain/feed_ranking.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/social/domain/social_entities.dart';
import 'package:unisphere/features/social/presentation/providers/social_providers.dart';
import 'package:unisphere/features/student_tools/domain/study_streak.dart';
import 'package:unisphere/features/student_tools/presentation/student_tools_providers.dart';

/// Three things worth a look right now: streak, next event, top discussion.
class CampusPulse extends ConsumerWidget {
  const CampusPulse({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final StudyStreak streak = ref.watch(studyStreakProvider);
    final DateTime now = DateTime.now();
    final CampusEventEntity? event =
        (ref.watch(eventsProvider).value ?? const <CampusEventEntity>[])
            .where((CampusEventEntity e) => !e.isOver(now))
            .firstOrNull;
    final CommunityPostEntity? post = FeedRanking.sort(
      ref.watch(communityPostsProvider).value ?? const <CommunityPostEntity>[],
      FeedSort.hot,
    ).firstOrNull;

    return UniSphereCard(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: <Widget>[
          _PulseRow(
            icon: Icons.local_fire_department_rounded,
            marked: streak.studiedToday,
            title: streak.current == 0
                ? 'Start a study streak'
                : streak.current == 1
                ? '1 day streak'
                : '${streak.current} day streak',
            detail: streak.studiedToday
                ? 'Done for today'
                : streak.current == 0
                ? 'One focus session is enough'
                : 'Study today to keep it',
            onTap: () => context.push(AppRoutes.streaks),
          ),
          _PulseRow(
            icon: Icons.event_rounded,
            title: event?.title ?? 'No events planned',
            detail: event == null
                ? 'Be the one who plans something'
                : '${DateTimeFormatter.dayLabel(event.startsAt)}, ${DateTimeFormatter.formatTime(event.startsAt)} · ${event.location}',
            onTap: () => context.push(
              event == null ? AppRoutes.events : AppRoutes.eventPath(event.id),
            ),
          ),
          _PulseRow(
            icon: Icons.forum_rounded,
            title: post?.headline ?? 'Nothing posted yet',
            detail: post == null
                ? 'Start the first discussion'
                : 'Popular now, by ${post.authorName}',
            onTap: () => post == null
                ? context.go(AppRoutes.community)
                : context.push(AppRoutes.communityPostPath(post.id)),
          ),
        ],
      ),
    );
  }
}

class _PulseRow extends StatelessWidget {
  const _PulseRow({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
    this.marked = false,
  });

  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback onTap;
  final bool marked;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 10,
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: marked
                    ? AppColors.marker
                    : theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              ),
              child: Icon(
                icon,
                size: 20,
                color: marked ? AppColors.onMarker : theme.colorScheme.primary,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
