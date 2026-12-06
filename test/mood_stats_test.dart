import 'package:flutter_test/flutter_test.dart';

import 'package:moodiary/models/mood.dart';
import 'package:moodiary/models/mood_stats.dart';
import 'package:moodiary/models/trigger.dart';

void main() {
  // A fixed "now" (Mon Dec 7 2026, 14:00) keeps the tests deterministic.
  final now = DateTime(2026, 12, 7, 14);

  group('MoodStats.compute', () {
    test('empty entries yield empty stats', () {
      final stats = MoodStats.compute(const [], now: now);
      expect(stats, MoodStats.empty);
      expect(stats.currentStreak, 0);
      expect(stats.longestStreak, 0);
      expect(stats.totalEntries, 0);
    });

    test('counts distinct days, not entries', () {
      final stats = MoodStats.compute([
        MoodEntry(mood: Mood.happy, loggedAt: DateTime(2026, 12, 7, 8)),
        MoodEntry(mood: Mood.good, loggedAt: DateTime(2026, 12, 7, 20)),
        MoodEntry(mood: Mood.sad, loggedAt: DateTime(2026, 12, 6, 9)),
      ], now: now);

      expect(stats.totalEntries, 3);
      expect(stats.totalDaysLogged, 2);
      expect(stats.currentStreak, 2);
      expect(stats.longestStreak, 2);
    });

    test('current streak survives an unlogged today via the yesterday grace',
        () {
      final stats = MoodStats.compute([
        MoodEntry(mood: Mood.happy, loggedAt: DateTime(2026, 12, 6, 8)),
        MoodEntry(mood: Mood.happy, loggedAt: DateTime(2026, 12, 5, 8)),
      ], now: now);

      expect(stats.currentStreak, 2);
      expect(stats.longestStreak, 2);
    });

    test('current streak is 0 when the last log was 2+ days ago', () {
      final stats = MoodStats.compute([
        MoodEntry(mood: Mood.happy, loggedAt: DateTime(2026, 12, 4, 8)),
      ], now: now);

      expect(stats.currentStreak, 0);
      expect(stats.longestStreak, 1);
    });

    test('streaks run across a month boundary', () {
      final stats = MoodStats.compute([
        MoodEntry(mood: Mood.happy, loggedAt: DateTime(2026, 12, 31, 8)),
        MoodEntry(mood: Mood.happy, loggedAt: DateTime(2027, 1, 1, 8)),
      ], now: DateTime(2027, 1, 1, 9));

      expect(stats.currentStreak, 2);
      expect(stats.longestStreak, 2);
    });

    test('longest streak ignores gaps while current uses the grace day', () {
      final stats = MoodStats.compute([
        MoodEntry(mood: Mood.happy, loggedAt: DateTime(2026, 11, 1)),
        MoodEntry(mood: Mood.happy, loggedAt: DateTime(2026, 11, 2)),
        MoodEntry(mood: Mood.happy, loggedAt: DateTime(2026, 11, 3)),
        MoodEntry(mood: Mood.happy, loggedAt: DateTime(2026, 11, 10)),
        MoodEntry(mood: Mood.happy, loggedAt: DateTime(2026, 11, 11)),
      ], now: DateTime(2026, 11, 12));

      expect(stats.longestStreak, 3);
      // Last log was "yesterday", so the run of Nov 10-11 is still alive.
      expect(stats.currentStreak, 2);
    });

    test('counts distinct moods and triggers', () {
      final stats = MoodStats.compute([
        MoodEntry(mood: Mood.happy, loggedAt: DateTime(2026, 12, 1),
            triggers: [Trigger.sleep, Trigger.work]),
        MoodEntry(mood: Mood.good, loggedAt: DateTime(2026, 12, 2),
            triggers: [Trigger.sleep]),
        MoodEntry(mood: Mood.awful, loggedAt: DateTime(2026, 12, 3),
            triggers: [Trigger.exercise, Trigger.food]),
      ], now: DateTime(2026, 12, 4));

      expect(stats.distinctMoods, 3);
      expect(stats.distinctTriggers, 4);
    });

    test('notedEntries counts notes and reflections, once per entry', () {
      final stats = MoodStats.compute([
        MoodEntry(mood: Mood.happy, loggedAt: DateTime(2026, 12, 1),
            note: 'x'),
        MoodEntry(mood: Mood.happy, loggedAt: DateTime(2026, 12, 2),
            promptResponse: 'y'),
        MoodEntry(mood: Mood.happy, loggedAt: DateTime(2026, 12, 3),
            note: 'a', promptResponse: 'b'),
        MoodEntry(mood: Mood.happy, loggedAt: DateTime(2026, 12, 4)),
      ], now: DateTime(2026, 12, 5));

      expect(stats.notedEntries, 3);
    });
  });
}