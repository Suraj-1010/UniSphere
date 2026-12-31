import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:unisphere/features/study/domain/entities/study_entities.dart';

/// Study days in a row, worked out from logged sessions.
class StudyStreak {
  const StudyStreak({
    required this.current,
    required this.longest,
    required this.studiedToday,
    required this.totalMinutes,
    required this.minutesByDay,
  });

  factory StudyStreak.from(
    Iterable<StudySessionEntity> sessions, {
    required DateTime now,
  }) {
    final Map<DateTime, int> byDay = <DateTime, int>{};
    for (final StudySessionEntity s in sessions) {
      if (s.durationMinutes > 0) {
        final DateTime d = dayOf(s.completedAt);
        byDay[d] = (byDay[d] ?? 0) + s.durationMinutes;
      }
    }

    int longest = 0;
    int run = 0;
    DateTime? previous;
    for (final DateTime d in byDay.keys.toList()..sort()) {
      run = previous != null && addDays(previous, 1) == d ? run + 1 : 1;
      longest = math.max(longest, run);
      previous = d;
    }

    // Today still has time, so a run that reached yesterday is alive.
    final DateTime today = dayOf(now);
    final bool studiedToday = byDay.containsKey(today);
    int current = 0;
    for (
      DateTime d = studiedToday ? today : addDays(today, -1);
      byDay.containsKey(d);
      d = addDays(d, -1)
    ) {
      current++;
    }

    return StudyStreak(
      current: current,
      longest: longest,
      studiedToday: studiedToday,
      totalMinutes: byDay.values.fold(0, (int a, int b) => a + b),
      minutesByDay: byDay,
    );
  }

  final int current;
  final int longest;
  final bool studiedToday;
  final int totalMinutes;

  /// Keyed by local midnight.
  final Map<DateTime, int> minutesByDay;

  static DateTime dayOf(DateTime at) {
    final DateTime l = at.toLocal();
    return DateTime(l.year, l.month, l.day);
  }

  /// Calendar days, so daylight-saving changes do not break a streak.
  static DateTime addDays(DateTime day, int n) =>
      DateTime(day.year, day.month, day.day + n);

  /// The Monday that starts a [weeks]-week calendar ending this week.
  static DateTime calendarStart(DateTime now, int weeks) {
    final DateTime today = dayOf(now);
    return addDays(today, -(today.weekday - 1) - (weeks - 1) * 7);
  }
}

/// A milestone with visible progress.
class StudyBadge {
  const StudyBadge({
    required this.title,
    required this.goal,
    required this.icon,
    required this.progress,
    required this.target,
  });

  final String title;
  final String goal;
  final IconData icon;
  final int progress;
  final int target;

  bool get isEarned => progress >= target;

  static List<StudyBadge> all(StudyStreak s, {required int flashcards}) {
    final int hours = s.totalMinutes ~/ 60;
    return <StudyBadge>[
      StudyBadge(
        title: 'First step',
        goal: 'Log one study session',
        icon: Icons.flag_rounded,
        progress: s.totalMinutes > 0 ? 1 : 0,
        target: 1,
      ),
      StudyBadge(
        title: 'Warmed up',
        goal: 'Study 3 days in a row',
        icon: Icons.local_fire_department_rounded,
        progress: s.longest,
        target: 3,
      ),
      StudyBadge(
        title: 'Full week',
        goal: 'Study 7 days in a row',
        icon: Icons.calendar_view_week_rounded,
        progress: s.longest,
        target: 7,
      ),
      StudyBadge(
        title: 'Habit formed',
        goal: 'Study 30 days in a row',
        icon: Icons.emoji_events_rounded,
        progress: s.longest,
        target: 30,
      ),
      StudyBadge(
        title: 'Ten hours in',
        goal: 'Study for 10 hours in total',
        icon: Icons.timer_rounded,
        progress: hours,
        target: 10,
      ),
      StudyBadge(
        title: 'Deep focus',
        goal: 'Study for 50 hours in total',
        icon: Icons.psychology_rounded,
        progress: hours,
        target: 50,
      ),
      StudyBadge(
        title: 'Card shark',
        goal: 'Make 25 flashcards',
        icon: Icons.style_rounded,
        progress: flashcards,
        target: 25,
      ),
    ];
  }
}
