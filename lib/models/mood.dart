import 'dart:math';

import 'package:flutter/material.dart';

import 'trigger.dart';

/// The set of moods a user can log.
///
/// Each mood carries a label and an accent color used across the UI
/// (timeline cards, the tap button, etc).
enum Mood {
  happy('Happy', Color(0xFFFFC857)),
  good('Good', Color(0xFF8AC926)),
  neutral('Neutral', Color(0xFF90A4AE)),
  sad('Sad', Color(0xFF4A90E2)),
  awful('Awful', Color(0xFFE76F51));

  const Mood(this.label, this.color);

  final String label;
  final Color color;
}

/// A single mood log entry.
class MoodEntry {
  /// Creates a brand-new entry with a generated id.
  MoodEntry({
    required this.mood,
    required this.loggedAt,
    this.note,
    this.promptResponse,
    this.triggers = const [],
    DateTime? updatedAt,
  })  : id = _generateId(),
        updatedAt = updatedAt ?? loggedAt,
        deletedAt = null;

  const MoodEntry._({
    required this.id,
    required this.mood,
    required this.loggedAt,
    required this.note,
    required this.promptResponse,
    required this.triggers,
    required this.updatedAt,
    this.deletedAt,
  });

  /// Restores an entry from persistence, keeping its original id.
  factory MoodEntry.restore({
    required String id,
    required Mood mood,
    required DateTime loggedAt,
    String? note,
    String? promptResponse,
    List<Trigger> triggers = const [],
    DateTime? updatedAt,
    DateTime? deletedAt,
  }) {
    return MoodEntry._(
      id: id,
      mood: mood,
      loggedAt: loggedAt,
      note: note,
      promptResponse: promptResponse,
      triggers: triggers,
      updatedAt: updatedAt ?? loggedAt,
      deletedAt: deletedAt,
    );
  }

  final String id;
  final Mood mood;
  final DateTime loggedAt;
  final String? note;
  final String? promptResponse;
  final List<Trigger> triggers;

  /// Last time the entry changed (creation counts). Drives last-writer-wins
  /// during sync.
  final DateTime updatedAt;

  /// Set when the entry was deleted; lets deletes converge across devices.
  /// Null for live entries.
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;

  /// UUID v4 — unique per entry across devices, unlike timestamp ids.
  static final Random _rng = Random.secure();

  static String _generateId() {
    final bytes = List<int>.generate(16, (_) => _rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // RFC 4122 variant
    String hex(int b) => b.toRadixString(16).padLeft(2, '0');
    final h = bytes.map(hex).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-'
        '${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  MoodEntry copyWith({
    Mood? mood,
    DateTime? loggedAt,
    String? note,
    String? promptResponse,
    List<Trigger>? triggers,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearNote = false,
    bool clearPromptResponse = false,
    bool clearDeletedAt = false,
  }) {
    return MoodEntry._(
      id: id,
      mood: mood ?? this.mood,
      loggedAt: loggedAt ?? this.loggedAt,
      note: clearNote ? null : (note ?? this.note),
      promptResponse:
          clearPromptResponse ? null : (promptResponse ?? this.promptResponse),
      triggers: triggers ?? this.triggers,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    );
  }
}
