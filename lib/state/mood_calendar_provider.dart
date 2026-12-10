import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/mood.dart';
import 'mood_entries_provider.dart';

String _dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

/// Mood entries grouped by calendar day, newest-first within each day.
///
/// Used by the calendar heatmap: the first entry of a day is the mood its
/// cell is colored with.
final entriesByDayProvider = Provider<Map<String, List<MoodEntry>>>((ref) {
  final entries = ref.watch(moodEntriesProvider);
  final byDay = <String, List<MoodEntry>>{};
  for (final entry in entries) {
    byDay.putIfAbsent(_dayKey(entry.loggedAt), () => <MoodEntry>[]).add(entry);
  }
  return byDay;
});