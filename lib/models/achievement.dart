import 'package:flutter/material.dart';

import 'mood_stats.dart';

/// Visual rarity tier for an achievement.
enum AchievementTier { bronze, silver, gold }

/// Theme-aware styling for [AchievementTier].
extension AchievementTierStyle on AchievementTier {
  Color get color => switch (this) {
        AchievementTier.bronze => const Color(0xFFCD7F32),
        AchievementTier.silver => const Color(0xFFB0BEC5),
        AchievementTier.gold => const Color(0xFFFFC857),
      };

  String get label => switch (this) {
        AchievementTier.bronze => 'Bronze',
        AchievementTier.silver => 'Silver',
        AchievementTier.gold => 'Gold',
      };
}

/// Which [MoodStats] field an achievement measures.
enum AchievementMetric {
  totalEntries,
  totalDaysLogged,
  longestStreak,
  distinctMoods,
  distinctTriggers,
  notedEntries,
}

/// A static achievement definition.
class Achievement {
  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.tier,
    required this.metric,
    required this.target,
  });

  final String id;
  final String title;
  final String description;
  final IconData icon;
  final AchievementTier tier;
  final AchievementMetric metric;
  final int target;
}

/// The full catalog, ordered bronze → gold.
const List<Achievement> kAchievements = [
  // Bronze — early wins.
  Achievement(
    id: 'first_steps',
    title: 'First Steps',
    description: 'Log your very first mood.',
    icon: Icons.flag,
    tier: AchievementTier.bronze,
    metric: AchievementMetric.totalEntries,
    target: 1,
  ),
  Achievement(
    id: 'full_spectrum',
    title: 'Full Spectrum',
    description: 'Feel and log all five moods.',
    icon: Icons.palette,
    tier: AchievementTier.bronze,
    metric: AchievementMetric.distinctMoods,
    target: 5,
  ),
  Achievement(
    id: 'in_their_words',
    title: 'In Their Words',
    description: 'Add a note or reflection to 10 entries.',
    icon: Icons.edit_note,
    tier: AchievementTier.bronze,
    metric: AchievementMetric.notedEntries,
    target: 10,
  ),
  // Silver — consistency.
  Achievement(
    id: 'seven_day_spark',
    title: 'Seven-Day Spark',
    description: 'Reach 7 days in a row.',
    icon: Icons.local_fire_department,
    tier: AchievementTier.silver,
    metric: AchievementMetric.longestStreak,
    target: 7,
  ),
  Achievement(
    id: 'settled_in',
    title: 'Settled In',
    description: 'Log 25 moods in total.',
    icon: Icons.calendar_month,
    tier: AchievementTier.silver,
    metric: AchievementMetric.totalEntries,
    target: 25,
  ),
  Achievement(
    id: 'curious_mind',
    title: 'Curious Mind',
    description: 'Tag 5 different triggers.',
    icon: Icons.explore,
    tier: AchievementTier.silver,
    metric: AchievementMetric.distinctTriggers,
    target: 5,
  ),
  // Gold — aspirational.
  Achievement(
    id: 'month_master',
    title: 'Month Master',
    description: 'Reach 30 days in a row.',
    icon: Icons.workspace_premium,
    tier: AchievementTier.gold,
    metric: AchievementMetric.longestStreak,
    target: 30,
  ),
  Achievement(
    id: 'century',
    title: 'Century',
    description: 'Log 100 moods in total.',
    icon: Icons.military_tech,
    tier: AchievementTier.gold,
    metric: AchievementMetric.totalEntries,
    target: 100,
  ),
  Achievement(
    id: 'complete_explorer',
    title: 'Complete Explorer',
    description: 'Use all 10 trigger types.',
    icon: Icons.map,
    tier: AchievementTier.gold,
    metric: AchievementMetric.distinctTriggers,
    target: 10,
  ),
];

/// How close the user is to one achievement.
class AchievementProgress {
  const AchievementProgress({
    required this.achievement,
    required this.current,
    required this.target,
  });

  final Achievement achievement;
  final int current;
  final int target;

  bool get unlocked => current >= target;

  /// 0.0 → 1.0 completion, clamped.
  double get fraction =>
      target <= 0 ? 1.0 : (current / target).clamp(0.0, 1.0);

  /// How many more units are needed (0 once unlocked).
  int get remaining => (target - current).clamp(0, target);
}

/// Evaluates every achievement against [stats].
List<AchievementProgress> evaluateAchievements(MoodStats stats) => [
      for (final a in kAchievements)
        AchievementProgress(
          achievement: a,
          current: _metricValue(stats, a.metric),
          target: a.target,
        ),
    ];

int _metricValue(MoodStats stats, AchievementMetric metric) =>
    switch (metric) {
      AchievementMetric.totalEntries => stats.totalEntries,
      AchievementMetric.totalDaysLogged => stats.totalDaysLogged,
      AchievementMetric.longestStreak => stats.longestStreak,
      AchievementMetric.distinctMoods => stats.distinctMoods,
      AchievementMetric.distinctTriggers => stats.distinctTriggers,
      AchievementMetric.notedEntries => stats.notedEntries,
    };