import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/coping.dart';

/// Persistence boundary for the coping library: daily completion counts and
/// the thought-record micro-journal.
abstract interface class CopingRepository {
  /// How many times [tool] was completed on [day].
  Future<int> completions(CopingTool tool, DateTime day);

  /// Records one completed session of [tool] on [day].
  Future<void> recordCompletion(CopingTool tool, DateTime day);

  /// Saved thought records, newest first.
  Future<List<ThoughtRecord>> loadThoughtRecords();

  Future<void> addThoughtRecord(ThoughtRecord record);
}

/// [SharedPreferences]-backed [CopingRepository].
class SharedPrefsCopingRepository implements CopingRepository {
  static const String completionsKey = 'coping_completions_v1';
  static const String thoughtsKey = 'coping_thought_records_v1';

  SharedPreferences? _prefs;

  Future<SharedPreferences> _instance() async =>
      _prefs ??= await SharedPreferences.getInstance();

  /// Day key — the same unpadded format the rest of the app uses.
  static String dayKey(DateTime day) => '${day.year}-${day.month}-${day.day}';

  Map<String, dynamic> _decodeCompletions(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : {};
    } catch (_) {
      return {};
    }
  }

  @override
  Future<int> completions(CopingTool tool, DateTime day) async {
    try {
      final prefs = await _instance();
      final map = _decodeCompletions(prefs.getString(completionsKey));
      final value = map['${tool.name}|${dayKey(day)}'];
      return value is int ? value : 0;
    } catch (_) {
      return 0;
    }
  }

  @override
  Future<void> recordCompletion(CopingTool tool, DateTime day) async {
    try {
      final prefs = await _instance();
      final map = _decodeCompletions(prefs.getString(completionsKey));
      final key = '${tool.name}|${dayKey(day)}';
      final current = map[key];
      map[key] = (current is int ? current : 0) + 1;
      await prefs.setString(completionsKey, jsonEncode(map));
    } catch (_) {}
  }

  @override
  Future<List<ThoughtRecord>> loadThoughtRecords() async {
    try {
      final prefs = await _instance();
      final raw = prefs.getString(thoughtsKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final records = <ThoughtRecord>[];
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          records.add(ThoughtRecord.fromJson(item));
        }
      }
      records.sort((a, b) => b.at.compareTo(a.at));
      return records;
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> addThoughtRecord(ThoughtRecord record) async {
    try {
      final prefs = await _instance();
      final existing = await loadThoughtRecords();
      await prefs.setString(
        thoughtsKey,
        jsonEncode([record.toJson(), ...existing.map((r) => r.toJson())]),
      );
    } catch (_) {}
  }
}