import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/community/presentation/providers/feed_providers.dart';
import 'package:unisphere/features/social/domain/social_entities.dart';
import 'package:unisphere/features/social/presentation/providers/social_providers.dart';
import 'package:unisphere/features/social/presentation/widgets/follow_button.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:unisphere/shared/widgets/person_avatar.dart';

/// Desktop companion to the feed: what is trending, what is on, who to follow.
class CommunitySideColumn extends ConsumerWidget {
  const CommunitySideColumn({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme text = Theme.of(context).textTheme;
    final List<MapEntry<String, int>> tags = ref.watch(trendingTagsProvider);
    final DateTime now = DateTime.now();
    final List<CampusEventEntity> events =
        (ref.watch(eventsProvider).value ?? const <CampusEventEntity>[])
            .where((CampusEventEntity e) => !e.isOver(now))
            .take(3)
            .toList();
    final Set<String> following =
        ref.watch(followingProvider).value ?? const <String>{};
    final List<CampusDirectoryMember> people =
        (ref.watch(campusDirectoryProvider).value ??
                const <CampusDirectoryMember>[])
            .where((CampusDirectoryMember m) => !following.contains(m.userId))
            .take(4)
            .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(0, AppSpacing.md, 0, AppSpacing.xl),
      children: <Widget>[
        if (tags.isNotEmpty)
          _Panel(
            title: 'Trending this week',
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final (int i, MapEntry<String, int> t) in tags.indexed)
                  TagChip(tag: t.key, count: t.value, highlight: i == 0),
              ],
            ),
          ),
        if (events.isNotEmpty)
          _Panel(
            title: 'Coming up',
            action: TextButton(
              onPressed: () => context.push(AppRoutes.events),
              child: const Text('All events'),
            ),
            child: Column(
              children: <Widget>[
                for (final CampusEventEntity e in events)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    minTileHeight: 52,
                    title: Text(
                      e.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall,
                    ),
                    subtitle: Text(
                      '${DateTimeFormatter.dayLabel(e.startsAt)}, ${DateTimeFormatter.formatTime(e.startsAt)}',
                      style: text.bodySmall,
                    ),
                    onTap: () => context.push(AppRoutes.eventPath(e.id)),
                  ),
              ],
            ),
          ),
        if (people.isNotEmpty)
          _Panel(
            title: 'People on campus',
            child: Column(
              children: <Widget>[
                for (final CampusDirectoryMember m in people)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: PersonAvatar(
                      userId: m.userId,
                      name: m.displayName,
                      radius: 18,
                    ),
                    title: Text(
                      m.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall,
                    ),
                    subtitle: Text(
                      m.role.isTeacher
                          ? 'Teacher'
                          : m.department ?? m.role.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall,
                    ),
                    trailing: FollowButton(userId: m.userId, compact: true),
                    onTap: () => context.push(AppRoutes.personPath(m.userId)),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class TagChip extends StatelessWidget {
  const TagChip({
    required this.tag,
    required this.count,
    this.highlight = false,
    super.key,
  });

  final String tag;
  final int count;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      backgroundColor: highlight ? AppColors.marker : null,
      side: highlight ? BorderSide.none : null,
      label: Text(
        count > 1 ? '#$tag · $count' : '#$tag',
        style: highlight ? const TextStyle(color: AppColors.onMarker) : null,
      ),
      onPressed: () => context.push(AppRoutes.searchPath('#$tag')),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.child, this.action});

  final String title;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: UniSphereCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                ?action,
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            child,
          ],
        ),
      ),
    );
  }
}
