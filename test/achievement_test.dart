import 'package:flutter_test/flutter_test.dart';

import 'package:moodiary/models/achievement.dart';
import 'package:moodiary/models/mood_stats.dart';

MoodStats _stats({
  int currentStreak = 0,
  int longestStreak = 0,
  int totalDaysLogged = 0,
  int totalEntries = 0,
  int distinctMoods = 0,
  int distinctTriggers = 0,
  int notedEntries = 0,
}) =>
    MoodStats(
      currentStreak: currentStreak,
      longestStreak: longestStreak,
      protectedDays: 0,
      totalDaysLogged: totalDaysLogged,
      totalEntries: totalEntries,
      distinctMoods: distinctMoods,
      distinctTriggers: distinctTriggers,
      notedEntries: notedEntries,
    );

AchievementProgress _byId(List<AchievementProgress> all, String id) =>
    all.firstWhere((p) => p.achievement.id == id);

void main() {
  group('kAchievements', () {
    test('has nine achievements with unique ids and positive targets', () {
      expect(kAchievements, hasLength(9));
      final ids = kAchievements.map((a) => a.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
      for (final a in kAchievements) {
        expect(a.target, greaterThan(0));
        expect(a.title, isNotEmpty);
        expect(a.description, isNotEmpty);
      }
    });
  });

  group('evaluateAchievements', () {
    test('unlocks nothing for empty stats', () {
      final all = evaluateAchievements(MoodStats.empty);
      expect(all, hasLength(9));
      expect(all.where((p) => p.unlocked), isEmpty);
    });

    test('the very first entry unlocks First Steps only', () {
      final all = evaluateAchievements(
          _stats(totalEntries: 1, totalDaysLogged: 1, distinctMoods: 1));
      expect(_byId(all, 'first_steps').unlocked, isTrue);
      expect(all.where((p) => p.unlocked), hasLength(1));
    });

    test('streak achievements key off the longest run, not the current one',
        () {
      final seven = evaluateAchievements(
          _stats(currentStreak: 0, longestStreak: 7, totalEntries: 7));
      expect(_byId(seven, 'seven_day_spark').unlocked, isTrue);
      expect(_byId(seven, 'month_master').unlocked, isFalse);

      final thirty = evaluateAchievements(
          _stats(longestStreak: 30, totalEntries: 30));
      expect(_byId(thirty, 'month_master').unlocked, isTrue);
    });

    test('progress fraction and remaining are computed correctly', () {
      final all = evaluateAchievements(_stats(totalEntries: 10));
      final settled = _byId(all, 'settled_in');
      expect(settled.target, 25);
      expect(settled.current, 10);
      expect(settled.unlocked, isFalse);
      expect(settled.fraction, closeTo(0.4, 1e-9));
      expect(settled.remaining, 15);
    });

    test('variety achievements track moods and triggers', () {
      final fiveMoods =
          evaluateAchievements(_stats(distinctMoods: 5, totalEntries: 5));
      expect(_byId(fiveMoods, 'full_spectrum').unlocked, isTrue);

      final fiveTriggers =
          evaluateAchievements(_stats(distinctTriggers: 5, totalEntries: 5));
      expect(_byId(fiveTriggers, 'curious_mind').unlocked, isTrue);
      expect(_byId(fiveTriggers, 'complete_explorer').unlocked, isFalse);

      final allTriggers =
          evaluateAchievements(_stats(distinctTriggers: 10, totalEntries: 10));
      expect(_byId(allTriggers, 'complete_explorer').unlocked, isTrue);
    });

    test('the reflection achievement counts noted entries', () {
      final ten = evaluateAchievements(_stats(notedEntries: 10, totalEntries: 12));
      expect(_byId(ten, 'in_their_words').unlocked, isTrue);

      final nine = evaluateAchievements(_stats(notedEntries: 9, totalEntries: 12));
      expect(_byId(nine, 'in_their_words').unlocked, isFalse);
      expect(_byId(nine, 'in_their_words').remaining, 1);
    });

    test('fraction clamps at 1.0 past the target', () {
      final all = evaluateAchievements(_stats(totalEntries: 250));
      expect(_byId(all, 'settled_in').fraction, 1.0);
      expect(_byId(all, 'settled_in').remaining, 0);
    });
  });

  group('AchievementTier', () {
    test('each tier has a color and label', () {
      for (final tier in AchievementTier.values) {
        expect(tier.color.a, greaterThan(0));
        expect(tier.label, isNotEmpty);
      }
    });
  });
}