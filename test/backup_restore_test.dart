import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:moodiary/main.dart';
import 'package:moodiary/models/mood.dart';
import 'package:moodiary/models/mood_backup.dart';
import 'package:moodiary/models/trigger.dart';
import 'package:moodiary/screens/settings_screen.dart';
import 'package:moodiary/widgets/mood_picker.dart';

String _twoEntryBackup() {
  final now = DateTime.now();
  return MoodBackup.encode([
    MoodEntry.restore(
      id: 'x',
      mood: Mood.happy,
      loggedAt: now.subtract(const Duration(days: 1)),
      note: 'Restored day',
    ),
    MoodEntry.restore(id: 'y', mood: Mood.good, loggedAt: now),
  ]);
}

Finder _restoreField() => find.descendant(
    of: find.byType(AlertDialog), matching: find.byType(TextField));

Future<void> _openSettings(WidgetTester tester) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Settings'));
  await tester.pumpAndSettle();
  expect(find.byType(SettingsScreen), findsOneWidget);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('MoodBackup', () {
    test('round-trips entries through encode/tryDecode', () {
      final entries = [
        MoodEntry.restore(
          id: 'a',
          mood: Mood.happy,
          loggedAt: DateTime(2026, 12, 1, 9),
          note: 'great day',
          promptResponse: 'sunshine',
          triggers: [Trigger.sleep, Trigger.exercise],
        ),
        MoodEntry.restore(
          id: 'b',
          mood: Mood.sad,
          loggedAt: DateTime(2026, 12, 2, 21),
        ),
      ];

      final raw =
          MoodBackup.encode(entries, exportedAt: DateTime(2026, 12, 10));
      final backup = MoodBackup.tryDecode(raw);

      expect(backup, isNotNull);
      expect(backup!.version, MoodBackup.currentVersion);
      expect(backup.exportedAt, DateTime(2026, 12, 10));
      expect(backup.entries, hasLength(2));
      expect(backup.entries.first.id, 'a');
      expect(backup.entries.first.mood, Mood.happy);
      expect(backup.entries.first.note, 'great day');
      expect(backup.entries.first.promptResponse, 'sunshine');
      expect(
          backup.entries.first.triggers, [Trigger.sleep, Trigger.exercise]);
      expect(backup.entries.first.loggedAt, DateTime(2026, 12, 1, 9));
      expect(backup.entries.last.mood, Mood.sad);
      expect(backup.entries.last.loggedAt, DateTime(2026, 12, 2, 21));
    });

    test('rejects input that is not a Moodiary backup', () {
      expect(MoodBackup.tryDecode('not json'), isNull);
      expect(MoodBackup.tryDecode('{}'), isNull);
      expect(MoodBackup.tryDecode('[]'), isNull);
      expect(MoodBackup.tryDecode('{"app":"other"}'), isNull);
      expect(
          MoodBackup.tryDecode(
              '{"app":"moodiary","version":99,"entries":[{"id":"a","mood":"happy","loggedAt":1}]}'),
          isNull);
      expect(
          MoodBackup.tryDecode(
              '{"app":"moodiary","version":1,"entries":[]}'),
          isNull);
      expect(
          MoodBackup.tryDecode(
              '{"app":"moodiary","version":1,"entries":"nope"}'),
          isNull);
    });

    test('accepts a bare entry array as a legacy backup', () {
      const raw =
          '[{"id":"a","mood":"happy","loggedAt":1764583200000,"triggers":[]}]';
      final backup = MoodBackup.tryDecode(raw);
      expect(backup, isNotNull);
      expect(backup!.entries.single.id, 'a');
      expect(backup.entries.single.mood, Mood.happy);
    });
  });

  testWidgets('restores a pasted backup and undoes it',
      (WidgetTester tester) async {
    await _openSettings(tester);

    await tester.tap(find.text('Restore from backup'));
    await tester.pumpAndSettle();

    await tester.enterText(_restoreField(), _twoEntryBackup());
    await tester.pump();
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();

    expect(find.text('Restored 2 entries.'), findsOneWidget);

    // Undo clears the diary again.
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Restored 2 entries.'), findsNothing);

    // Re-restore and verify the entries land in the journal.
    await tester.tap(find.text('Restore from backup'));
    await tester.pumpAndSettle();
    await tester.enterText(_restoreField(), _twoEntryBackup());
    await tester.pump();
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(find.text('Restored 2 entries.'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Journal'));
    await tester.pumpAndSettle();
    expect(find.text('Restored day'), findsOneWidget);
  });

  testWidgets('restore rejects a non-backup inline',
      (WidgetTester tester) async {
    await _openSettings(tester);

    await tester.tap(find.text('Restore from backup'));
    await tester.pumpAndSettle();

    await tester.enterText(_restoreField(), 'not a backup');
    await tester.pump();
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();

    expect(find.text('That doesn\'t look like a Moodiary backup.'),
        findsOneWidget);
    // The dialog stays open and nothing was restored.
    expect(find.text('Cancel'), findsOneWidget);
  });

  testWidgets('offers a JSON backup in the export dialog',
      (WidgetTester tester) async {
    // Fail the share sheet instantly and make Clipboard.setData succeed,
    // so ShareService deterministically lands on its clipboard fallback
    // (same setup as the CSV export test in widget_test.dart).
    const shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
    final binaryMessenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    binaryMessenger.setMockMethodCallHandler(shareChannel,
        (MethodCall call) async {
      throw PlatformException(code: 'unavailable');
    });
    binaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (MethodCall call) async => null);
    addTearDown(() {
      binaryMessenger.setMockMethodCallHandler(shareChannel, null);
      binaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    // The export dialog requires at least one entry, so log one first.
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(MoodPicker), matching: find.text('Happy')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log Happy'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    tester.view.physicalSize = const Size(800, 1600);
    await tester.pump();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export your diary'));
    await tester.pumpAndSettle();

    expect(find.text('Backup as JSON'), findsOneWidget);
    await tester.tap(find.text('Backup as JSON'));
    await tester.pumpAndSettle();

    // The dialog closes and the clipboard fallback reports the outcome.
    // ('Export your diary' also titles the Settings row, so scope to the
    // dialog.)
    expect(
        find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Export your diary')),
        findsNothing);
    expect(find.text('Copied to clipboard'), findsOneWidget);
  });
}