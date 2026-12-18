import 'package:shared_preferences/shared_preferences.dart';

import '../models/mood.dart';
import '../models/mood_entry_serializers.dart';

/// Persistence boundary for the mood diary.
///
/// The [SharedPrefsMoodRepository] implementation is local-only (today's
/// behavior). Sync implementations layer on top of this interface without
/// providers or widgets ever talking to storage directly.
abstract interface class MoodRepository {
  /// All persisted entries, including tombstoned ones.
  Future<List<MoodEntry>> loadEntries();

  /// Replaces the persisted entry list wholesale.
  Future<void> saveEntries(List<MoodEntry> entries);

  /// Id → deletion time for entries deleted at some point — lets deletes
  /// converge across devices during sync, and lets a newer edit (undo)
  /// beat an older delete.
  Future<Map<String, DateTime>> loadTombstones();

  Future<void> saveTombstones(Map<String, DateTime> tombstones);
}

/// [SharedPreferences]-backed [MoodRepository]. Storage failures are
/// swallowed so a broken disk can never take the UI down (entries stay
/// in memory for the session).
class SharedPrefsMoodRepository implements MoodRepository {
  static const String entriesKey = 'mood_entries_v1';
  static const String tombstonesKey = 'mood_tombstones_v1';

  SharedPreferences? _prefs;

  Future<SharedPreferences> _instance() async =>
      _prefs ??= await SharedPreferences.getInstance();

  @override
  Future<List<MoodEntry>> loadEntries() async {
    try {
      final prefs = await _instance();
      return MoodEntrySerializers.decode(prefs.getString(entriesKey));
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> saveEntries(List<MoodEntry> entries) async {
    try {
      final prefs = await _instance();
      await prefs.setString(entriesKey, MoodEntrySerializers.encode(entries));
    } catch (_) {}
  }

  @override
  Future<Map<String, DateTime>> loadTombstones() async {
    try {
      final prefs = await _instance();
      final raw = prefs.getStringList(tombstonesKey);
      if (raw == null) return const {};
      final result = <String, DateTime>{};
      for (final item in raw) {
        final sep = item.lastIndexOf('|');
        if (sep <= 0) continue;
        final millis = int.tryParse(item.substring(sep + 1));
        if (millis == null) continue;
        result[item.substring(0, sep)] =
            DateTime.fromMillisecondsSinceEpoch(millis);
      }
      return result;
    } catch (_) {
      return const {};
    }
  }

  @override
  Future<void> saveTombstones(Map<String, DateTime> tombstones) async {
    try {
      final prefs = await _instance();
      await prefs.setStringList(
        tombstonesKey,
        [
          for (final entry in tombstones.entries)
            '${entry.key}|${entry.value.millisecondsSinceEpoch}',
        ],
      );
    } catch (_) {}
  }
}