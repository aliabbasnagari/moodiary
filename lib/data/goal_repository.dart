import 'package:shared_preferences/shared_preferences.dart';

import '../models/goal.dart';

/// Persistence boundary for the daily/weekly logging goal.
abstract interface class GoalRepository {
  Future<Goal> loadGoal();

  Future<void> saveGoal(Goal goal);
}

/// [SharedPreferences]-backed [GoalRepository].
class SharedPrefsGoalRepository implements GoalRepository {
  static const String goalKey = 'mood_goal_v1';

  SharedPreferences? _prefs;

  Future<SharedPreferences> _instance() async =>
      _prefs ??= await SharedPreferences.getInstance();

  @override
  Future<Goal> loadGoal() async {
    try {
      final prefs = await _instance();
      return Goal.decode(prefs.getString(goalKey));
    } catch (_) {
      return const Goal();
    }
  }

  @override
  Future<void> saveGoal(Goal goal) async {
    try {
      final prefs = await _instance();
      await prefs.setString(goalKey, goal.encode());
    } catch (_) {}
  }
}