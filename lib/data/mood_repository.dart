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

  /// Ids of entries deleted at some point — lets deletes converge across
  /// devices during sync.
  Future<Set<String>> loadTombstones();

  Future<void> saveTombstones(Set<String> ids);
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
  Future<Set<String>> loadTombstones() async {
    try {
      final prefs = await _instance();
      final raw = prefs.getStringList(tombstonesKey);
      if (raw == null) return const {};
      return raw.toSet();
    } catch (_) {
      return const {};
    }
  }

  @override
  Future<void> saveTombstones(Set<String> ids) async {
    try {
      final prefs = await _instance();
      await prefs.setStringList(tombstonesKey, ids.toList());
    } catch (_) {}
  }
}