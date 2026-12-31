import 'package:intl/intl.dart';

/// Centralized date and greeting helpers for UniSphere views.
abstract final class DateTimeFormatter {
  static String greetingForHour(int hour) {
    if (hour < 12) {
      return 'Good morning';
    }
    if (hour < 17) {
      return 'Good afternoon';
    }
    return 'Good evening';
  }

  static String formatFullDate(DateTime date) {
    return DateFormat('EEEE, MMMM d').format(date);
  }

  static String formatShortDateTime(DateTime dateTime) {
    return DateFormat('MMM d, h:mm a').format(dateTime);
  }

  static String formatMinutesDuration(int totalMinutes) {
    if (totalMinutes < 60) {
      return '${totalMinutes}m';
    }
    final int hours = totalMinutes ~/ 60;
    final int remainingMinutes = totalMinutes % 60;
    if (remainingMinutes == 0) {
      return '${hours}h';
    }
    return '${hours}h ${remainingMinutes}m';
  }

  /// Compact age for feeds and chats: `now`, `5m`, `3h`, `2d`, then the date.
  static String timeAgo(DateTime at, {DateTime? now}) {
    final Duration age = (now ?? DateTime.now()).difference(at);
    if (age.inMinutes < 1) {
      return 'now';
    }
    if (age.inHours < 1) {
      return '${age.inMinutes}m';
    }
    if (age.inDays < 1) {
      return '${age.inHours}h';
    }
    return age.inDays < 7
        ? '${age.inDays}d'
        : DateFormat('MMM d').format(at);
  }

  static String formatTime(DateTime at) => DateFormat('h:mm a').format(at);

  /// `Today`, `Yesterday`, `Tomorrow`, or `Fri, Jan 8`.
  static String dayLabel(DateTime at, {DateTime? now}) {
    final DateTime today = now ?? DateTime.now();
    final int diff = DateTime.utc(at.year, at.month, at.day)
        .difference(DateTime.utc(today.year, today.month, today.day))
        .inDays;
    return switch (diff) {
      0 => 'Today',
      1 => 'Tomorrow',
      -1 => 'Yesterday',
      _ => DateFormat('EEE, MMM d').format(at),
    };
  }
}
