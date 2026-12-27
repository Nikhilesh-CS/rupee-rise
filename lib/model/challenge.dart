import 'package:rupee_rise/app/config.dart';

/// Pure domain helpers for the 365-day RupeeRise 2027 savings challenge.
///
/// Totals are never persisted in Firestore; they are always derived from the
/// validated set of ticked day numbers (1..365).
abstract final class ChallengeMath {
  static bool isValidDay(int day) =>
      day >= AppConfig.minDay && day <= AppConfig.maxDay;

  /// Filters to valid, unique day numbers sorted ascending.
  static List<int> normalizeDays(Iterable<int> rawDays) {
    final unique = <int>{};
    for (final day in rawDays) {
      if (isValidDay(day)) {
        unique.add(day);
      }
    }
    final sorted = unique.toList()..sort();
    return sorted;
  }

  /// Calculates total saved in rupees from any collection of days.
  /// Duplicates and out-of-range values are ignored.
  static int totalSaved(Iterable<int> rawDays) {
    var sum = 0;
    for (final day in normalizeDays(rawDays)) {
      sum += day;
    }
    return sum;
  }

  static int remainingAmount(Iterable<int> rawDays) {
    return AppConfig.targetTotalInr - totalSaved(rawDays);
  }

  static int completedCount(Iterable<int> rawDays) {
    return normalizeDays(rawDays).length;
  }

  static double progressFraction(Iterable<int> rawDays) {
    return totalSaved(rawDays) / AppConfig.targetTotalInr;
  }

  /// Returns the current calendar date in India Standard Time (UTC+05:30).
  static DateTime toIstDate(DateTime instant) {
    final ist = instant.toUtc().add(AppConfig.istOffset);
    return DateTime.utc(ist.year, ist.month, ist.day);
  }

  /// Returns true on or after 1 January 2027, 00:00:00 IST.
  static bool isLaunched(DateTime instant) {
    return !instant.toUtc().isBefore(AppConfig.launchDateIstUtc);
  }

  /// Number of IST calendar days remaining until 1 January 2027.
  /// Returns 0 once launched.
  static int daysUntilLaunch(DateTime instant) {
    if (isLaunched(instant)) {
      return 0;
    }
    final todayIst = toIstDate(instant);
    final launchIst = DateTime.utc(2027, 1, 1);
    final diff = launchIst.difference(todayIst).inDays;
    return diff < 0 ? 0 : diff;
  }

  /// Returns the 1-indexed day of the 2027 challenge (1..365) for [instant] in IST,
  /// or null if outside 2027.
  static int? challengeDayForDate(DateTime instant) {
    final istDate = toIstDate(instant);
    if (istDate.year != 2027) {
      return null;
    }
    final jan1 = DateTime.utc(2027, 1, 1);
    final day = istDate.difference(jan1).inDays + 1;
    return isValidDay(day) ? day : null;
  }

  /// Milestone streak lengths that trigger community celebration alerts.
  static const List<int> streakMilestones = [
    2,
    3,
    5,
    7,
    10,
    14,
    21,
    30,
    50,
    75,
    100,
    150,
    200,
    250,
    300,
    365,
  ];

  /// Longest consecutive run of ticked days anywhere in `1..365`.
  static int longestStreak(Iterable<int> rawDays) {
    final sorted = normalizeDays(rawDays);
    if (sorted.isEmpty) {
      return 0;
    }
    var best = 1;
    var current = 1;
    for (var i = 1; i < sorted.length; i++) {
      if (sorted[i] == sorted[i - 1] + 1) {
        current++;
        if (current > best) {
          best = current;
        }
      } else {
        current = 1;
      }
    }
    return best;
  }

  /// Current active consecutive-day streak ending on today (IST) or yesterday
  /// (so users don't lose their streak before saving today). Returns 0 before
  /// launch day.
  static int currentStreak(Iterable<int> rawDays, DateTime now) {
    if (!isLaunched(now)) {
      return 0;
    }
    final paidSet = normalizeDays(rawDays).toSet();
    if (paidSet.isEmpty) {
      return 0;
    }
    final today = challengeDayForDate(now) ?? AppConfig.maxDay;
    int cursor;
    if (paidSet.contains(today)) {
      cursor = today;
    } else if (today > AppConfig.minDay && paidSet.contains(today - 1)) {
      cursor = today - 1;
    } else {
      return 0;
    }

    var count = 0;
    while (cursor >= AppConfig.minDay && paidSet.contains(cursor)) {
      count++;
      cursor--;
    }
    return count;
  }

  /// Returns the highest celebration milestone reached by [streak], or null if
  /// below 2 consecutive days.
  static int? highestCrossedMilestone(int streak) {
    int? hit;
    for (final milestone in streakMilestones) {
      if (streak >= milestone) {
        hit = milestone;
      } else {
        break;
      }
    }
    return hit;
  }
}
