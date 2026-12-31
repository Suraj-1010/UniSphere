import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/core/utils/ui_feedback.dart';
import 'package:unisphere/features/community/domain/entities/community_entities.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';

/// Poll options. Results appear once I have voted; my vote can be changed.
class PollView extends ConsumerWidget {
  const PollView(this.post, {super.key});

  final CommunityPostEntity post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final String me = ref.watch(communityRepositoryProvider).activeUserId;
    final int? mine = post.pollVotes[me];
    final int total = post.pollVotes.length;
    final bool showResults = mine != null || post.authorId == me;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final (int i, String option) in post.pollOptions.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Semantics(
              button: true,
              selected: mine == i,
              child: Material(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => guardUi(
                    context,
                    () => ref
                        .read(communityPostsProvider.notifier)
                        .vote(post.id, i),
                  ),
                  child: Stack(
                    children: <Widget>[
                      if (showResults && total > 0)
                        Positioned.fill(
                          child: AnimatedFractionallySizedBox(
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOut,
                            alignment: Alignment.centerLeft,
                            widthFactor: post.votesFor(i) / total,
                            child: ColoredBox(
                              color: mine == i
                                  ? AppColors.marker
                                  : scheme.primary.withValues(alpha: 0.18),
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                option,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color:
                                      mine == i && post.votesFor(i) / total > 0.6
                                      ? AppColors.onMarker
                                      : null,
                                ),
                              ),
                            ),
                            if (mine == i)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: Icon(
                                  Icons.check_circle_rounded,
                                  size: 16,
                                  color: scheme.onSurface,
                                ),
                              ),
                            if (showResults && total > 0)
                              Text(
                                '${(post.votesFor(i) * 100 / total).round()}%',
                                style: theme.textTheme.labelLarge,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        Text(
          <String>[
            '$total ${total == 1 ? 'vote' : 'votes'}',
            if (!showResults) 'vote to see results',
          ].join(' · '),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
