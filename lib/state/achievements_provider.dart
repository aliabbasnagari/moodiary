import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/achievement.dart';
import '../models/mood_stats.dart';
import 'goals_provider.dart';
import 'mood_entries_provider.dart';

const _kCelebratedKey = 'celebrated_achievements_v1';

/// Derived mood statistics, recomputed whenever entries change.
///
/// The user's weekly goal feeds streak protection: met weeks cover missed
/// days as grace days (see [MoodStats.compute]).
final moodStatsProvider = Provider<MoodStats>((ref) {
  final entries = ref.watch(moodEntriesProvider);
  final goal = ref.watch(goalsProvider);
  return MoodStats.compute(entries, weeklyGoal: goal.weeklyTarget);
});

/// Every achievement with its live progress.
final achievementProgressProvider = Provider<List<AchievementProgress>>((ref) {
  final stats = ref.watch(moodStatsProvider);
  return evaluateAchievements(stats);
});

/// Ids of achievements that are currently unlocked.
final unlockedAchievementsProvider = Provider<Set<String>>((ref) {
  final progress = ref.watch(achievementProgressProvider);
  return progress
      .where((p) => p.unlocked)
      .map((p) => p.achievement.id)
      .toSet();
});

/// Which achievements the user has already celebrated (so we don't re-pop).
class CelebratedState {
  const CelebratedState({this.ids = const {}, this.loaded = false});

  final Set<String> ids;
  final bool loaded;
}

class CelebratedAchievementsNotifier
    extends StateNotifier<CelebratedState> {
  CelebratedAchievementsNotifier() : super(const CelebratedState()) {
    _ready = _load();
  }

  late final Future<void> _ready;

  /// Completes once the persisted celebrated-set has been loaded.
  Future<void> get whenLoaded => _ready;

  Future<void> _load() async {
    Set<String> ids = const {};
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kCelebratedKey);
      if (raw != null && raw.isNotEmpty) {
        ids = raw.split(',').where((s) => s.isNotEmpty).toSet();
      }
    } catch (_) {
      // Storage unavailable: treat as nothing celebrated yet.
    }
    if (!mounted) return;
    state = CelebratedState(ids: ids, loaded: true);
  }

  /// Marks [ids] as celebrated and persists the union.
  Future<void> markCelebrated(Iterable<String> ids) async {
    final toAdd = ids.toSet();
    if (toAdd.isEmpty) return;
    final next = {...state.ids, ...toAdd};
    state = CelebratedState(ids: next, loaded: true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kCelebratedKey, next.join(','));
    } catch (_) {
      // Ignore write failures; in-memory state stays correct for the session.
    }
  }
}

final celebratedAchievementsProvider = StateNotifierProvider<
    CelebratedAchievementsNotifier, CelebratedState>((ref) {
  return CelebratedAchievementsNotifier();
});

/// Unlocked achievements the user hasn't celebrated yet.
///
/// Empty until the persisted celebrated-set has loaded, so a returning user
/// never sees a stale "new" flash on cold start.
final newlyUnlockedProvider = Provider<List<AchievementProgress>>((ref) {
  final celebrated = ref.watch(celebratedAchievementsProvider);
  if (!celebrated.loaded) return const [];
  return ref
      .watch(achievementProgressProvider)
      .where((p) => p.unlocked && !celebrated.ids.contains(p.achievement.id))
      .toList();
});