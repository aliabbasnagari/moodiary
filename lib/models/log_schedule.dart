import 'dart:math' as math;

import 'goal.dart';

/// Learns the user's typical logging time-of-day from entry timestamps
/// (PHASES.md Phase 5 — smart reminders).
///
/// Kept Flutter-free and pure (like MoodStats) so the math is trivially
/// unit testable: the input is timestamps, the output is minutes-from-
/// midnight, and the caller maps it to a `TimeOfDay`.
///
/// The mean is circular (wrap-safe): logging at 11:50 PM and 12:10 AM
/// averages to just after midnight, never to noon.
class LogSchedule {
  LogSchedule._();

  /// Minimum evidence before proposing anything.
  static const int minEntries = 5;
  static const int minDistinctDays = 3;

  /// Entries older than this stop counting — habits drift.
  static const int lookbackDays = 30;

  /// Suggested times snap to 15-minute steps so they read as credible.
  static const int snapMinutes = 15;

  /// Below this vector concentration the times are too scattered to guess.
  static const double minConcentration = 0.3;

  /// The typical logging time in minutes from local midnight (0–1439),
  /// snapped to [snapMinutes], or null when there isn't enough evidence.
  ///
  /// [now] defaults to the current time but is injectable for tests.
  static int? learnTypicalMinutes(
    List<DateTime> timestamps, {
    DateTime? now,
  }) {
    final reference = now ?? DateTime.now();
    final cutoff = reference.subtract(const Duration(days: lookbackDays));

    final recent =
        timestamps.where((t) => t.isAfter(cutoff)).toList(growable: false);
    if (recent.length < minEntries) return null;

    final days = <String>{
      for (final t in recent) dayKeyOf(t),
    };
    if (days.length < minDistinctDays) return null;

    // Circular mean of the time-of-day angles.
    const dayMinutes = 24 * 60;
    var x = 0.0;
    var y = 0.0;
    for (final t in recent) {
      final minutesOfDay = t.hour * 60 +
          t.minute +
          t.second / 60.0 +
          t.millisecond / 60000.0;
      final angle = 2 * math.pi * minutesOfDay / dayMinutes;
      x += math.cos(angle);
      y += math.sin(angle);
    }
    x /= recent.length;
    y /= recent.length;

    // A near-zero resultant means the times are scattered around the clock.
    if (math.sqrt(x * x + y * y) < minConcentration) return null;

    var angle = math.atan2(y, x);
    if (angle < 0) angle += 2 * math.pi;
    final minutes = angle / (2 * math.pi) * dayMinutes;

    // Snap to 15-minute steps, wrapping 1440 back to 0.
    return ((minutes / snapMinutes).round() * snapMinutes % dayMinutes)
        .round();
  }
}