import 'mood.dart';
import 'goal.dart';
import 'trigger.dart';

/// A pure, derived snapshot of everything the streak/achievement features
/// need, computed from the full entry list.
///
/// Kept free of Flutter and Riverpod so the day math is trivially unit
/// testable. [compute] is the only entry point.
class MoodStats {
  const MoodStats({
    required this.currentStreak,
    required this.longestStreak,
    required this.totalDaysLogged,
    required this.totalEntries,
    required this.distinctMoods,
    required this.distinctTriggers,
    required this.notedEntries,
  });

  /// Consecutive logged days ending today (or yesterday, if today isn't
  /// logged yet). 0 when the run is broken.
  final int currentStreak;

  /// The longest run of consecutive logged days, all time.
  final int longestStreak;

  /// Number of distinct calendar days with at least one entry.
  final int totalDaysLogged;

  /// Total number of entries.
  final int totalEntries;

  /// How many of the [Mood] values the user has logged at least once.
  final int distinctMoods;

  /// How many of the [Trigger] values the user has tagged at least once.
  final int distinctTriggers;

  /// Entries that carry a note or a prompt reflection.
  final int notedEntries;

  static const MoodStats empty = MoodStats(
    currentStreak: 0,
    longestStreak: 0,
    totalDaysLogged: 0,
    totalEntries: 0,
    distinctMoods: 0,
    distinctTriggers: 0,
    notedEntries: 0,
  );

  /// Computes [MoodStats] from [entries]. [now] defaults to the current time
  /// but is injectable for deterministic tests.
  factory MoodStats.compute(List<MoodEntry> entries, {DateTime? now}) {
    if (entries.isEmpty) return empty;
    final reference = now ?? DateTime.now();

    final dayKeys = <String>{};
    final moods = <Mood>{};
    final triggers = <Trigger>{};
    var noted = 0;

    for (final e in entries) {
      dayKeys.add(dayKeyOf(e.loggedAt));
      moods.add(e.mood);
      triggers.addAll(e.triggers);
      final hasText =
          (e.note?.isNotEmpty ?? false) || (e.promptResponse?.isNotEmpty ?? false);
      if (hasText) noted++;
    }

    return MoodStats(
      currentStreak: _currentStreak(dayKeys, reference),
      longestStreak: _longestStreak(dayKeys),
      totalDaysLogged: dayKeys.length,
      totalEntries: entries.length,
      distinctMoods: moods.length,
      distinctTriggers: triggers.length,
      notedEntries: noted,
    );
  }
}

/// Whole-day index (days since the Unix epoch) for a calendar date.
///
/// Uses a UTC-midnight [DateTime] so daylight-saving transitions can't make
/// two adjacent calendar days differ by 23 or 25 hours.
int _epochDay(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/
    const Duration(days: 1).inMilliseconds;

DateTime _parseDayKey(String key) {
  final parts = key.split('-');
  return DateTime(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}

int _currentStreak(Set<String> dayKeys, DateTime reference) {
  final todayKey = dayKeyOf(reference);
  final yesterday = DateTime(reference.year, reference.month, reference.day - 1);
  final yesterdayKey = dayKeyOf(yesterday);

  // The run is still alive if the user logged today or (grace) yesterday.
  String? anchor;
  if (dayKeys.contains(todayKey)) {
    anchor = todayKey;
  } else if (dayKeys.contains(yesterdayKey)) {
    anchor = yesterdayKey;
  } else {
    return 0;
  }

  var streak = 0;
  var cursor = _parseDayKey(anchor);
  while (dayKeys.contains(dayKeyOf(cursor))) {
    streak++;
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  }
  return streak;
}

int _longestStreak(Set<String> dayKeys) {
  final numbers = dayKeys.map((k) => _epochDay(_parseDayKey(k))).toList()
    ..sort((a, b) => b.compareTo(a));

  var longest = 0;
  var run = 0;
  int? previous;
  for (final n in numbers) {
    run = (previous != null && previous - n == 1) ? run + 1 : 1;
    if (run > longest) longest = run;
    previous = n;
  }
  return longest;
}