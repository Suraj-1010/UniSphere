import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:unisphere/app/frame/app_frame.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/features/share/share_sheet.dart';
import 'package:unisphere/features/student_tools/domain/study_streak.dart';
import 'package:unisphere/features/student_tools/presentation/student_tools_providers.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';
import 'package:unisphere/features/study/presentation/providers/study_providers.dart';

/// Study streak, twelve weeks at a glance, and badges.
class StreaksScreen extends ConsumerWidget {
  const StreaksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final StudyStreak streak = ref.watch(studyStreakProvider);
    final List<StudyBadge> badges = StudyBadge.all(
      streak,
      flashcards:
          (ref.watch(flashcardsProvider).value ?? const <FlashcardEntity>[])
              .length,
    );
    final TextTheme text = Theme.of(context).textTheme;
    final String days = streak.current == 1 ? 'day' : 'days';

    return Scaffold(
      appBar: AppBar(
        leading: appBarFallbackLeading(context, AppRoutes.home),
        title: const Text('Streak & Badges'),
        actions: <Widget>[
          if (streak.current > 0)
            IconButton(
              tooltip: 'Share streak',
              onPressed: () => showShareSheet(
                context,
                ShareContent(
                  title: 'My study streak',
                  text:
                      'I have studied ${streak.current} $days in a row on UniSphere.',
                  route: AppRoutes.home,
                ),
              ),
              icon: const Icon(Icons.send_outlined),
            ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: AppColors.marker,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${streak.current} $days',
                        style: text.displaySmall?.copyWith(
                          fontSize: 44,
                          color: AppColors.onMarker,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        streak.studiedToday
                            ? 'Today is done. See you tomorrow.'
                            : streak.current > 0
                            ? 'Study today to keep your streak.'
                            : 'Finish one focus session to start a streak.',
                        style: text.bodyLarge?.copyWith(
                          color: AppColors.onMarker,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Longest ${streak.longest} · ${DateTimeFormatter.formatMinutesDuration(streak.totalMinutes)} in total',
                        style: text.bodyMedium?.copyWith(
                          color: AppColors.onMarker,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!streak.studiedToday) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  UniSphereButton(
                    label: 'Start a focus session',
                    icon: Icons.play_arrow_rounded,
                    expand: true,
                    onPressed: () => context.go(AppRoutes.study),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                UniSphereCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text('Last 12 weeks', style: text.titleLarge),
                      const SizedBox(height: AppSpacing.sm),
                      _Heatmap(streak),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Badges', style: text.titleLarge),
                const SizedBox(height: AppSpacing.xs),
                for (final StudyBadge b in badges) _BadgeRow(b),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Weeks as columns, Monday on top; darker means more minutes.
class _Heatmap extends StatelessWidget {
  const _Heatmap(this.streak);

  static const int _weeks = 12;

  final StudyStreak streak;

  static Color _shade(ColorScheme scheme, int minutes) => switch (minutes) {
    0 => scheme.surfaceContainerHighest,
    < 30 => scheme.primary.withValues(alpha: 0.3),
    < 60 => scheme.primary.withValues(alpha: 0.55),
    < 120 => scheme.primary.withValues(alpha: 0.78),
    _ => scheme.primary,
  };

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final DateTime now = DateTime.now();
    final DateTime today = StudyStreak.dayOf(now);
    final DateTime start = StudyStreak.calendarStart(now, _weeks);
    final int activeDays = streak.minutesByDay.keys
        .where((DateTime d) => !d.isBefore(start))
        .length;

    Widget square(Color color, {bool ring = false}) => Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(5),
        border: ring ? Border.all(color: scheme.onSurface, width: 1.5) : null,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Semantics(
          label: 'Studied on $activeDays days in the last 12 weeks',
          child: ExcludeSemantics(
            child: Row(
              children: <Widget>[
                for (int w = 0; w < _weeks; w++)
                  Expanded(
                    child: Column(
                      children: <Widget>[
                        for (int d = 0; d < 7; d++)
                          Builder(
                            builder: (_) {
                              final DateTime day = StudyStreak.addDays(
                                start,
                                w * 7 + d,
                              );
                              final int m = streak.minutesByDay[day] ?? 0;
                              return AspectRatio(
                                aspectRatio: 1,
                                child: Padding(
                                  padding: const EdgeInsets.all(2),
                                  child: day.isAfter(today)
                                      ? null
                                      : Tooltip(
                                          message:
                                              '${DateFormat('EEE, MMM d').format(day)}: ${m == 0 ? 'no study' : DateTimeFormatter.formatMinutesDuration(m)}',
                                          child: square(
                                            _shade(scheme, m),
                                            ring: day == today,
                                          ),
                                        ),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        ExcludeSemantics(
          child: Wrap(
            spacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text('Less', style: text.bodySmall),
              for (final int m in const <int>[0, 15, 45, 90, 150])
                SizedBox.square(
                  dimension: 14,
                  child: square(_shade(scheme, m)),
                ),
              Text('2 hours or more', style: text.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

class _BadgeRow extends StatelessWidget {
  const _BadgeRow(this.badge);

  final StudyBadge badge;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final bool earned = badge.isEarned;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: <Widget>[
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: earned
                    ? AppColors.marker
                    : scheme.surfaceContainerHighest,
                shape: BoxShape.circle,
              ),
              child: Icon(
                badge.icon,
                color: earned ? AppColors.onMarker : scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(badge.title, style: text.titleSmall),
                  Text(badge.goal, style: text.bodySmall),
                  if (!earned)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: LinearProgressIndicator(
                        value: badge.progress / badge.target,
                        minHeight: 5,
                        borderRadius: BorderRadius.circular(3),
                        backgroundColor: scheme.surfaceContainerHighest,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Text(
              earned ? 'Earned' : '${badge.progress}/${badge.target}',
              style: text.labelLarge,
            ),
          ],
        ),
      ),
    );
  }
}
