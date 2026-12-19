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
    required this.protectedDays,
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

  /// Missed days inside the current streak that weekly-goal protection
  /// ("streak freezes") covered. They extend the run's span but never add
  /// to its length.
  final int protectedDays;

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
    protectedDays: 0,
    totalDaysLogged: 0,
    totalEntries: 0,
    distinctMoods: 0,
    distinctTriggers: 0,
    notedEntries: 0,
  );

  /// Computes [MoodStats] from [entries]. [now] defaults to the current time
  /// but is injectable for deterministic tests.
  ///
  /// [weeklyGoal] enables streak protection (PHASES.md Phase 5): when the
  /// user met their weekly logging goal in a calendar week (Mon–Sun), missed
  /// days inside that week become grace days — they keep a live streak alive
  /// without counting toward its length. Null (or < 1) disables protection,
  /// which keeps the pre-Phase-5 behavior for callers that don't opt in.
  factory MoodStats.compute(List<MoodEntry> entries,
      {DateTime? now, int? weeklyGoal}) {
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

    final current = _currentStreak(dayKeys, reference, weeklyGoal);
    return MoodStats(
      currentStreak: current.streak,
      longestStreak: _longestStreak(dayKeys, weeklyGoal),
      protectedDays: current.protected,
      totalDaysLogged: dayKeys.length,
      totalEntries: entries.length,
      distinctMoods: moods.length,
      distinctTriggers: triggers.length,
      notedEntries: noted,
    );
  }
}

DateTime _parseDayKey(String key) {
  final parts = key.split('-');
  return DateTime(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}

/// True when the Mon–Sun week containing [day] has at least [weeklyGoal]
/// logged days — the "streak freeze" rule. A goal below 1 never protects
/// (it would make every logged week cover itself, forever).
bool _weekGoalMet(Set<String> dayKeys, DateTime day, int? weeklyGoal) {
  if (weeklyGoal == null || weeklyGoal < 1) return false;
  final monday = DateTime(day.year, day.month, day.day - (day.weekday - 1));
  var logged = 0;
  for (var i = 0; i < 7; i++) {
    final d = DateTime(monday.year, monday.month, monday.day + i);
    if (dayKeys.contains(dayKeyOf(d))) logged++;
  }
  return logged >= weeklyGoal;
}

({int streak, int protected}) _currentStreak(
  Set<String> dayKeys,
  DateTime reference,
  int? weeklyGoal,
) {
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
    return (streak: 0, protected: 0);
  }

  var streak = 0;
  var protectedDays = 0;
  var cursor = _parseDayKey(anchor);
  while (true) {
    if (dayKeys.contains(dayKeyOf(cursor))) {
      streak++;
    } else if (_weekGoalMet(dayKeys, cursor, weeklyGoal)) {
      // Grace day: covered by a met weekly goal — the run continues, but
      // the missed day doesn't count toward its length.
      protectedDays++;
    } else {
      break;
    }
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  }
  return (streak: streak, protected: protectedDays);
}

int _longestStreak(Set<String> dayKeys, int? weeklyGoal) {
  final dates = dayKeys.map(_parseDayKey).toList()
    ..sort((a, b) => b.compareTo(a));

  var longest = 0;
  var run = 0;
  DateTime? previous;
  for (final d in dates) {
    if (previous != null) {
      // Every missed day between d and previous must be covered for the
      // run to continue across the gap.
      var covered = true;
      var cursor = DateTime(previous.year, previous.month, previous.day - 1);
      while (cursor.isAfter(d)) {
        if (!_weekGoalMet(dayKeys, cursor, weeklyGoal)) {
          covered = false;
          break;
        }
        cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
      }
      run = covered ? run + 1 : 1;
    } else {
      run = 1;
    }
    if (run > longest) longest = run;
    previous = d;
  }
  return longest;
}