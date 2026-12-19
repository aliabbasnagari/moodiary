import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:moodiary/models/goal.dart';
import 'package:moodiary/models/mood.dart';
import 'package:moodiary/models/mood_entry_serializers.dart';
import 'package:moodiary/models/trigger.dart';
import 'package:moodiary/state/achievements_provider.dart';
import 'package:moodiary/state/goals_provider.dart';
import 'package:moodiary/state/highlights_provider.dart';
import 'package:moodiary/state/mood_entries_provider.dart';
import 'package:moodiary/state/mood_forecast_provider.dart';
import 'package:moodiary/state/weekly_recap_provider.dart';

MoodEntry _entry(String id, Mood mood, DateTime at,
        {List<Trigger> triggers = const []}) =>
    MoodEntry.restore(id: id, mood: mood, loggedAt: at, triggers: triggers);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('WeeklyRecap.build', () {
    test('is empty when there are no entries at all', () {
      final recap = WeeklyRecap.build([], DateTime(2026, 11, 30));
      expect(recap.isEmpty, isTrue);
      expect(recap.entryCount, 0);
      expect(recap.dominantMood, isNull);
      expect(recap.happinessScore, 0);
      expect(recap.topTrigger, isNull);
      expect(recap.loggingDays, 0);
    });

    test('is empty when every entry falls outside the window', () {
      final recap = WeeklyRecap.build([
        _entry('old', Mood.happy, DateTime(2026, 11, 1)),
      ], DateTime(2026, 11, 30));
      expect(recap.isEmpty, isTrue);
    });

    test('counts moods, finds the dominant mood and top trigger, '
        'and excludes entries outside the window', () {
      final now = DateTime.now();
      final yesterday = DateTime(now.year, now.month, now.day - 1);
      final weekStart = DateTime(now.year, now.month, now.day - 6);

      final recap = WeeklyRecap.build([
        _entry('old', Mood.awful,
            DateTime(now.year, now.month, now.day - 7)),
        _entry('a', Mood.happy, now,
            triggers: [Trigger.sleep, Trigger.exercise]),
        _entry('b', Mood.happy, yesterday, triggers: [Trigger.sleep]),
      ], weekStart);

      expect(recap.isEmpty, isFalse);
      expect(recap.entryCount, 2);
      expect(recap.countsByMood[Mood.happy], 2);
      expect(recap.countsByMood[Mood.awful], 0);
      expect(recap.dominantMood, Mood.happy);
      expect(recap.happinessScore, 100);
      expect(recap.topTrigger, Trigger.sleep);
      expect(recap.loggingDays, 2);
      // Both logged days are equally happy, so best and worst day
      // both land on the first day processed.
      final todayKey = '${now.year}-${now.month}-${now.day}';
      expect(recap.bestDay, todayKey);
      expect(recap.worstDay, todayKey);
    });
  });

  group('highlightsProvider', () {
    test('computes streaks across gaps, day totals, and top days', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = DateTime(now.year, now.month, now.day - 1);
      final threeDaysAgo = DateTime(now.year, now.month, now.day - 3);

      container.read(moodEntriesProvider.notifier).state = [
        _entry('1', Mood.happy, today),
        _entry('2', Mood.good, yesterday),
        _entry('3', Mood.neutral, threeDaysAgo),
      ];

      final highlights = container.read(highlightsProvider);
      expect(highlights.totalDaysLogged, 3);
      expect(highlights.longestStreak, 2); // today + yesterday, then a gap
      expect(highlights.topDays, hasLength(3));
      expect(highlights.topDays.map((d) => d.happiness).toList(),
          [100, 80, 60]);
      expect(highlights.topDays.first.dominantMood, Mood.happy);
      expect(highlights.topDays.first.entryCount, 1);
      expect(highlights.topDays.first.date, today);
      expect(highlights.firstEntryDate,
          '${threeDaysAgo.year}-${threeDaysAgo.month}-${threeDaysAgo.day}');
    });

    test('is empty with no entries', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final highlights = container.read(highlightsProvider);
      expect(highlights.totalDaysLogged, 0);
      expect(highlights.longestStreak, 0);
      expect(highlights.topDays, isEmpty);
      expect(highlights.firstEntryDate, isNull);
    });
  });

  group('moodForecastProvider', () {
    test('reports "Not enough data" with no entries', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final forecast = container.read(moodForecastProvider);
      expect(forecast.label, 'Not enough data');
      expect(forecast.score, 0.5);
      expect(forecast.confidence, 0);
      expect(forecast.factors, isEmpty);

      // Let the accuracy-recording side effect finish before disposal.
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });

    test('weights momentum, the top trigger, and time of day', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(moodEntriesProvider.notifier).state = [
        _entry('1', Mood.happy, DateTime(2026, 12, 1),
            triggers: [Trigger.sleep]),
        _entry('2', Mood.happy, DateTime(2026, 12, 2),
            triggers: [Trigger.sleep]),
        _entry('3', Mood.happy, DateTime(2026, 12, 3)),
      ];

      final forecast = container.read(moodForecastProvider);

      // All-happy momentum is 1.0 and the Sleep signal is 0.5, so the
      // score lands in [0.65, 0.85] depending on the hour.
      expect(forecast.score, inInclusiveRange(0.6, 0.9));
      expect(forecast.label, isIn(['Trending up', 'Steady']));
      expect(forecast.reason, isNotEmpty);
      expect(forecast.confidence, closeTo(0.3, 1e-9));

      expect(forecast.factors, hasLength(3));
      expect(forecast.factors[1].name, 'Sleep');
      // Pins the trigger detail line: tagged days vs the overall average.
      expect(forecast.factors[1].detail,
          'Sleep days are 0.0 pts above your average');

      // Let the accuracy-recording side effect finish before disposal.
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });
  });

  group('moodStatsProvider streak protection', () {
    test('the weekly goal feeds grace-day protection', () async {
      final now = DateTime.now();
      DateTime day(int offset) =>
          DateTime(now.year, now.month, now.day + offset, 8);

      SharedPreferences.setMockInitialValues({
        // Weekly target 1: any week containing a log covers its missed days.
        'mood_goal_v1': const Goal(weeklyTarget: 1).encode(),
        'mood_entries_v1': MoodEntrySerializers.encode([
          MoodEntry(mood: Mood.happy, loggedAt: day(0)),
          MoodEntry(mood: Mood.happy, loggedAt: day(-1)),
          MoodEntry(mood: Mood.happy, loggedAt: day(-3)),
        ]),
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);
      // Providers are lazy — read them to kick off the loads, then let the
      // microtask chains finish.
      container.read(moodEntriesProvider);
      container.read(goalsProvider);
      await Future<void>.delayed(Duration.zero);

      final stats = container.read(moodStatsProvider);
      // day(-2) is a covered gap; the run continues through it to day(-3).
      expect(stats.currentStreak, greaterThanOrEqualTo(3));
      expect(stats.protectedDays, greaterThanOrEqualTo(1));
    });
  });
}