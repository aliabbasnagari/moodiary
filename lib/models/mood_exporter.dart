import 'package:intl/intl.dart';

import 'mood.dart';
import 'trigger.dart';

/// Builds plain-text and CSV representations of logged moods.
///
/// Pure Dart — no Flutter imports — so it is trivially unit-testable and can
/// be reused by the export dialog and the weekly report's "share" action.
abstract final class MoodExporter {
  /// ISO-ish timestamp, e.g. `2026-12-03T14:22:00.000`.
  static String _timestamp(DateTime at) =>
      DateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS").format(at);

  /// Quotes and escapes a single CSV field so commas, quotes, and newlines
  /// in notes never corrupt the column layout.
  static String _csvField(String value) {
    if (value.isEmpty) return '""';
    if (value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }

  /// Every entry as one CSV row, newest first, ready for a spreadsheet.
  static String csv(List<MoodEntry> entries) {
    final buffer = StringBuffer()
      ..writeln('id,logged_at,mood,note,prompt_response,triggers');
    for (final entry in entries) {
      final triggers = entry.triggers.map((t) => t.label).join('; ');
      buffer.writeln([
        entry.id,
        _timestamp(entry.loggedAt),
        entry.mood.label,
        _csvField(entry.note ?? ''),
        _csvField(entry.promptResponse ?? ''),
        _csvField(triggers),
      ].join(','));
    }
    return buffer.toString();
  }

  /// A human-readable diary, newest first, grouped by nothing — just a clean
  /// per-entry block.
  static String diary(List<MoodEntry> entries) {
    if (entries.isEmpty) return 'Your diary is empty so far.';

    final buffer = StringBuffer();
    final newest = entries.first.loggedAt;
    buffer.writeln('My Moodiary — ${DateFormat.yMMMMd().format(newest)}');
    buffer.writeln('${entries.length} ${entries.length == 1 ? 'entry' : 'entries'}');
    buffer.writeln(String.fromCharCode(0x2500) * 24);
    for (final entry in entries) {
      buffer.writeln(
          '${DateFormat('EEE, MMM d').format(entry.loggedAt)} · ${entry.mood.label}');
      if (entry.note != null && entry.note!.isNotEmpty) {
        buffer.writeln('    "${entry.note}"');
      }
      if (entry.promptResponse != null && entry.promptResponse!.isNotEmpty) {
        buffer.writeln('    → ${entry.promptResponse}');
      }
      if (entry.triggers.isNotEmpty) {
        buffer.writeln(
            '    (${entry.triggers.map((t) => t.label).join(', ')})');
      }
      buffer.writeln();
    }
    return buffer.toString();
  }

  /// A shareable summary of the last [days] days: range, count, mood
  /// distribution, top triggers, and an overall descriptor.
  static String weeklySummary(List<MoodEntry> entries, {int days = 7}) {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day - (days - 1));
    final recent = [
      for (final entry in entries)
        if (_isSameDay(entry.loggedAt, start) || entry.loggedAt.isAfter(start))
          entry,
    ];

    if (recent.isEmpty) {
      return 'No moods logged in the last $days days.';
    }

    final byMood = <Mood, int>{};
    final byTrigger = <Trigger, int>{};
    var valenceSum = 0.0;
    for (final entry in recent) {
      byMood.update(entry.mood, (v) => v + 1, ifAbsent: () => 1);
      for (final trigger in entry.triggers) {
        byTrigger.update(trigger, (v) => v + 1, ifAbsent: () => 1);
      }
      valenceSum += 4 - entry.mood.index;
    }
    final average = valenceSum / recent.length;

    final buffer = StringBuffer();
    buffer.writeln('Moodiary — last $days days');
    buffer.writeln('${DateFormat('MMM d').format(start)} to '
        '${DateFormat('MMM d').format(now)}');
    buffer.writeln();
    buffer.writeln('Moods: ${recent.length} logged');
    for (final mood in Mood.values) {
      final count = byMood[mood] ?? 0;
      if (count > 0) buffer.writeln('  ${mood.label}: $count');
    }
    buffer.writeln();
    buffer.writeln('Overall: ${overallDescriptor(average)}');
    if (byTrigger.isNotEmpty) {
      final top = byTrigger.entries
          .toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      buffer.writeln(
          'Top triggers: '
          '${top.take(3).map((e) => '${e.key.label} (${e.value})').join(', ')}');
    }
    return buffer.toString();
  }

  /// Maps an average valence (0..4) to a friendly one-word descriptor.
  static String overallDescriptor(double average) {
    if (average >= 3.5) return 'Bright';
    if (average >= 2.5) return 'Good';
    if (average >= 1.5) return 'Mixed';
    if (average >= 0.5) return 'Low';
    return 'Rough';
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
