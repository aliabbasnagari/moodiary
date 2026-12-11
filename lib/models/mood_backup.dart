import 'dart:convert';

import 'mood.dart';
import 'mood_entry_serializers.dart';

/// A versioned, restorable backup of the mood diary.
///
/// Wire format:
/// ```json
/// {
///   "app": "moodiary",
///   "version": 1,
///   "exportedAt": 1717000000000,
///   "entries": [ ...MoodEntrySerializers objects... ]
/// }
/// ```
class MoodBackup {
  const MoodBackup({
    required this.version,
    required this.exportedAt,
    required this.entries,
  });

  static const int currentVersion = 1;

  final int version;
  final DateTime exportedAt;
  final List<MoodEntry> entries;

  static String encode(List<MoodEntry> entries, {DateTime? exportedAt}) {
    return jsonEncode({
      'app': 'moodiary',
      'version': currentVersion,
      'exportedAt': (exportedAt ?? DateTime.now()).millisecondsSinceEpoch,
      // Reuse the persistence wire format for the entries themselves so
      // both formats stay in lockstep.
      'entries': jsonDecode(MoodEntrySerializers.encode(entries)),
    });
  }

  /// Parses [raw]; returns null when it isn't a Moodiary backup.
  ///
  /// A bare JSON array (the persistence wire format) is also accepted as a
  /// best-effort legacy backup.
  static MoodBackup? tryDecode(String raw) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return null;
    }

    if (decoded is List) {
      final entries = MoodEntrySerializers.decode(raw);
      if (entries.isEmpty) return null;
      return MoodBackup(
        version: currentVersion,
        exportedAt: DateTime.now(),
        entries: entries,
      );
    }

    if (decoded is! Map<String, dynamic>) return null;
    if (decoded['app'] != 'moodiary') return null;
    final version = decoded['version'];
    if (version is! int || version < 1 || version > currentVersion) {
      return null;
    }
    final entriesRaw = decoded['entries'];
    if (entriesRaw is! List || entriesRaw.isEmpty) return null;
    final entries = MoodEntrySerializers.decode(jsonEncode(entriesRaw));
    if (entries.isEmpty) return null;

    final exportedAtMs = decoded['exportedAt'];
    return MoodBackup(
      version: version,
      exportedAt: DateTime.fromMillisecondsSinceEpoch(
        exportedAtMs is int
            ? exportedAtMs
            : DateTime.now().millisecondsSinceEpoch,
      ),
      entries: entries,
    );
  }
}