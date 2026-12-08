import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:moodiary/models/mood.dart';
import 'package:moodiary/models/mood_exporter.dart';
import 'package:moodiary/models/trigger.dart';
import 'package:moodiary/services/share_service.dart';

MoodEntry _entry({
  required String id,
  required Mood mood,
  required DateTime at,
  String? note,
  String? promptResponse,
  List<Trigger> triggers = const [],
}) {
  return MoodEntry.restore(
    id: id,
    mood: mood,
    loggedAt: at,
    note: note,
    promptResponse: promptResponse,
    triggers: triggers,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MoodExporter.csv', () {
    test('writes a header row plus one row per entry', () {
      final csv = MoodExporter.csv([
        _entry(
          id: 'a',
          mood: Mood.happy,
          at: DateTime(2026, 12, 3, 14, 22),
          note: 'great',
          triggers: [Trigger.sleep, Trigger.exercise],
        ),
      ]);
      final lines = csv.trim().split('\n');
      expect(lines.first, 'id,logged_at,mood,note,prompt_response,triggers');
      expect(lines[1], 'a,2026-12-03T14:22:00.000,Happy,great,"",Sleep; Exercise');
    });

    test('quotes notes containing commas, quotes, and newlines', () {
      final csv = MoodExporter.csv([
        _entry(id: 'x', mood: Mood.good, at: DateTime(2026, 1, 1), note: 'a,b "c"\nd'),
      ]);
      expect(csv, contains('"a,b ""c""\nd"'));
    });

    test('renders empty notes and prompts as two double-quotes', () {
      final csv = MoodExporter.csv([
        _entry(id: 'e', mood: Mood.neutral, at: DateTime(2026, 5, 5)),
      ]);
      final line = csv.trim().split('\n')[1];
      expect(line, 'e,2026-05-05T00:00:00.000,Neutral,"","",""');
    });
  });

  group('MoodExporter.diary', () {
    test('says so when the diary is empty', () {
      expect(MoodExporter.diary([]), 'Your diary is empty so far.');
    });

    test('uses singular and plural entry counts', () {
      final one = MoodExporter.diary([
        _entry(id: 'a', mood: Mood.happy, at: DateTime(2026, 2, 2)),
      ]);
      expect(one, contains('1 entry'));

      final two = MoodExporter.diary([
        _entry(id: 'a', mood: Mood.happy, at: DateTime(2026, 2, 2)),
        _entry(id: 'b', mood: Mood.sad, at: DateTime(2026, 2, 1)),
      ]);
      expect(two, contains('2 entries'));
    });

    test('includes note, reflection, and triggers per entry', () {
      final diary = MoodExporter.diary([
        _entry(
          id: 'a',
          mood: Mood.good,
          at: DateTime(2026, 2, 2, 8),
          note: 'felt strong',
          promptResponse: 'because I slept well',
          triggers: [Trigger.exercise],
        ),
      ]);
      expect(diary, contains('Good'));
      expect(diary, contains('"felt strong"'));
      expect(diary, contains('→ because I slept well'));
      expect(diary, contains('(Exercise)'));
    });
  });

  group('MoodExporter.weeklySummary', () {
    test('reports when nothing was logged in the window', () {
      final old = _entry(
        id: 'old',
        mood: Mood.happy,
        at: DateTime.now().subtract(const Duration(days: 30)),
      );
      expect(MoodExporter.weeklySummary([old]),
          'No moods logged in the last 7 days.');
    });

    test('summarises recent moods, distribution, and triggers', () {
      final now = DateTime.now();
      final summary = MoodExporter.weeklySummary([
        _entry(
          id: 'a',
          mood: Mood.happy,
          at: now,
          triggers: [Trigger.sleep],
        ),
        _entry(
          id: 'b',
          mood: Mood.happy,
          at: now.subtract(const Duration(hours: 3)),
          triggers: [Trigger.sleep, Trigger.food],
        ),
        _entry(
          id: 'c',
          mood: Mood.awful,
          at: now.subtract(const Duration(days: 30)),
        ),
      ]);

      expect(summary, contains('Moodiary — last 7 days'));
      expect(summary, contains('Moods: 2 logged'));
      expect(summary, contains('Happy: 2'));
      // The 30-day-old Awful entry must be excluded from the summary.
      expect(summary.contains('Awful'), isFalse);
      expect(summary, contains('Overall: Bright'));
      expect(summary, contains('Top triggers: Sleep (2), Food (1)'));
    });
  });

  group('MoodExporter.overallDescriptor', () {
    test('maps valence averages to words at every boundary', () {
      expect(MoodExporter.overallDescriptor(4.0), 'Bright');
      expect(MoodExporter.overallDescriptor(3.5), 'Bright');
      expect(MoodExporter.overallDescriptor(3.49), 'Good');
      expect(MoodExporter.overallDescriptor(2.5), 'Good');
      expect(MoodExporter.overallDescriptor(2.49), 'Mixed');
      expect(MoodExporter.overallDescriptor(1.5), 'Mixed');
      expect(MoodExporter.overallDescriptor(1.49), 'Low');
      expect(MoodExporter.overallDescriptor(0.5), 'Low');
      expect(MoodExporter.overallDescriptor(0.0), 'Rough');
    });
  });

  group('ShareService', () {
    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    test('rejects empty text without touching any channel', () async {
      expect(await ShareService.share(''), ShareOutcome.failed);
      expect(await ShareService.share('   \n '), ShareOutcome.failed);
    });

    test('falls back to the clipboard when the share sheet is unavailable',
        () async {
      // Make Clipboard.setData succeed. The share_plus channel has no
      // handler in the test environment, so Share.share throws and the
      // service should land on its clipboard fallback.
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              SystemChannels.platform, (MethodCall call) async => null);

      expect(await ShareService.share('hello world'), ShareOutcome.copied);
    });
  });
}