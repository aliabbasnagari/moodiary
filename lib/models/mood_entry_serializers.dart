import 'dart:convert';

import 'mood.dart';
import 'trigger.dart';

/// Converts [MoodEntry] lists to/from a JSON string for persistence.
///
/// The wire format is a JSON array of objects:
/// ```json
/// [
///   {
///     "id": "9f2b…-uuid",
///     "mood": "happy",
///     "loggedAt": 1717000000000,
///     "updatedAt": 1717000000000,
///     "deletedAt": 1717000009999,
///     "note": "great day",
///     "promptResponse": "sunshine",
///     "triggers": ["sleep", "exercise"]
///   }
/// ]
/// ```
///
/// `updatedAt`/`deletedAt` are optional on read (v1 payloads lack them):
/// `updatedAt` falls back to `loggedAt`, `deletedAt` to null.
class MoodEntrySerializers {
  const MoodEntrySerializers._();

  static String encode(List<MoodEntry> entries) {
    return jsonEncode([
      for (final entry in entries)
        {
          'id': entry.id,
          'mood': entry.mood.name,
          'loggedAt': entry.loggedAt.millisecondsSinceEpoch,
          'updatedAt': entry.updatedAt.millisecondsSinceEpoch,
          if (entry.deletedAt != null)
            'deletedAt': entry.deletedAt!.millisecondsSinceEpoch,
          if (entry.note != null) 'note': entry.note,
          if (entry.promptResponse != null)
            'promptResponse': entry.promptResponse,
          'triggers': [for (final t in entry.triggers) t.name],
        }
    ]);
  }

  static List<MoodEntry> decode(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    final dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return const [];
    }
    if (decoded is! List) return const [];

    return [
      for (final item in decoded)
        if (item is Map<String, dynamic>) _decodeEntry(item),
    ];
  }

  static MoodEntry _decodeEntry(Map<String, dynamic> json) {
    final loggedAt = DateTime.fromMillisecondsSinceEpoch(
      (json['loggedAt'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
    );
    final updatedAtMs = json['updatedAt'];
    final deletedAtMs = json['deletedAt'];
    return MoodEntry.restore(
      id: (json['id'] as String?) ?? _fallbackId(),
      mood: Mood.values.firstWhere(
        (m) => m.name == json['mood'],
        orElse: () => Mood.neutral,
      ),
      loggedAt: loggedAt,
      note: json['note'] as String?,
      promptResponse: json['promptResponse'] as String?,
      triggers: [
        for (final name in (json['triggers'] as List? ?? const []))
          if (name is String)
            Trigger.values.firstWhere(
              (t) => t.name == name,
              orElse: () => Trigger.sleep,
            ),
      ],
      updatedAt: updatedAtMs is int
          ? DateTime.fromMillisecondsSinceEpoch(updatedAtMs)
          : loggedAt,
      deletedAt: deletedAtMs is int
          ? DateTime.fromMillisecondsSinceEpoch(deletedAtMs)
          : null,
    );
  }

  static String _fallbackId() {
    return DateTime.now().microsecondsSinceEpoch.toString();
  }
}
