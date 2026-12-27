import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:moodiary/data/coping_repository.dart';
import 'package:moodiary/data/mood_repository.dart';
import 'package:moodiary/data/repositories_provider.dart';
import 'package:moodiary/l10n/app_localizations.dart';
import 'package:moodiary/models/coping.dart';
import 'package:moodiary/models/mood.dart';
import 'package:moodiary/models/mood_entry_serializers.dart';
import 'package:moodiary/screens/breathing_screen.dart';
import 'package:moodiary/screens/coping_library_screen.dart';
import 'package:moodiary/screens/grounding_screen.dart';
import 'package:moodiary/screens/mood_home_screen.dart';
import 'package:moodiary/screens/thought_record_screen.dart';
import 'package:moodiary/state/coping_provider.dart';
import 'package:moodiary/state/mood_entries_provider.dart';

/// A fixed noon today + yesterday — date-boundary-safe fixtures.
DateTime get _todayNoon {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day, 12);
}

DateTime get _yesterdayNoon => _todayNoon.subtract(const Duration(days: 1));

String _dayKey(DateTime day) => SharedPrefsCopingRepository.dayKey(day);

class _FakeCopingRepository implements CopingRepository {
  final Map<String, int> counts = {};
  final List<ThoughtRecord> records = [];

  @override
  Future<int> completions(CopingTool tool, DateTime day) async =>
      counts['${tool.name}|${_dayKey(day)}'] ?? 0;

  @override
  Future<void> recordCompletion(CopingTool tool, DateTime day) async {
    final key = '${tool.name}|${_dayKey(day)}';
    counts[key] = (counts[key] ?? 0) + 1;
  }

  @override
  Future<List<ThoughtRecord>> loadThoughtRecords() async => List.of(records);

  @override
  Future<void> addThoughtRecord(ThoughtRecord record) async =>
      records.add(record);
}

class _FakeMoodRepo implements MoodRepository {
  List<MoodEntry> entries = const [];
  Map<String, DateTime> tombstones = const {};

  @override
  Future<List<MoodEntry>> loadEntries() async => entries;

  @override
  Future<void> saveEntries(List<MoodEntry> value) async =>
      entries = List.of(value);

  @override
  Future<Map<String, DateTime>> loadTombstones() async => tombstones;

  @override
  Future<void> saveTombstones(Map<String, DateTime> value) async =>
      tombstones = Map.of(value);
}

/// Seeds mood entries so the notifier's constructor load() picks them up.
void _seedMoodEntries(List<MoodEntry> entries) {
  SharedPreferences.setMockInitialValues({
    'mood_entries_v1': MoodEntrySerializers.encode(entries),
  });
}

void main() {
  group('SharedPrefsCopingRepository', () {
    late SharedPrefsCopingRepository repo;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      repo = SharedPrefsCopingRepository();
    });

    test('completion counts are per tool and per day', () async {
      await repo.recordCompletion(CopingTool.breathing, _todayNoon);
      await repo.recordCompletion(CopingTool.breathing, _todayNoon);
      await repo.recordCompletion(CopingTool.grounding, _todayNoon);
      await repo.recordCompletion(CopingTool.breathing, _yesterdayNoon);

      expect(await repo.completions(CopingTool.breathing, _todayNoon), 2);
      expect(await repo.completions(CopingTool.grounding, _todayNoon), 1);
      expect(await repo.completions(CopingTool.breathing, _yesterdayNoon), 1);
      expect(await repo.completions(CopingTool.thoughtRecord, _todayNoon), 0);
    });

    test('thought records round-trip, newest first', () async {
      final older = ThoughtRecord(
        at: _yesterdayNoon,
        situation: 'Standup',
        thought: 'Everyone hates me',
        evidence: 'No direct evidence',
        balanced: 'One rough standup is not a verdict',
      );
      final newer = ThoughtRecord(
        at: _todayNoon,
        situation: '',
        thought: 'I messed up',
        evidence: '',
        balanced: 'I fixed most of it',
      );
      await repo.addThoughtRecord(older);
      await repo.addThoughtRecord(newer);

      final loaded = await repo.loadThoughtRecords();
      expect(loaded, hasLength(2));
      expect(loaded.first.balanced, 'I fixed most of it');
      expect(loaded.first.at, newer.at);
      expect(loaded.last.thought, 'Everyone hates me');
      expect(loaded.last.situation, 'Standup');
    });

    test('corrupt storage degrades to empty, never throws', () async {
      SharedPreferences.setMockInitialValues({
        'coping_completions_v1': 'not json',
        'coping_thought_records_v1': '[1,2',
      });
      final r = SharedPrefsCopingRepository();
      expect(await r.completions(CopingTool.breathing, _todayNoon), 0);
      expect(await r.loadThoughtRecords(), isEmpty);
    });
  });

  group('coping providers', () {
    test('record increments the notifier state and persists', () async {
      final repo = _FakeCopingRepository();
      final container = ProviderContainer(overrides: [
        copingRepositoryProvider.overrideWithValue(repo),
      ]);
      addTearDown(container.dispose);

      final notifier = container.read(copingProvider.notifier);
      await Future<void>.delayed(Duration.zero); // let the initial load land
      await notifier.record(CopingTool.breathing);

      expect(container.read(copingProvider)[CopingTool.breathing], 1);
      expect(repo.counts['breathing|${_dayKey(DateTime.now())}'], 1);
    });

    test('todayMoodProvider picks the newest mood logged today', () async {
      final repo = _FakeMoodRepo()
        ..entries = [
          MoodEntry(mood: Mood.sad, loggedAt: _todayNoon),
          MoodEntry(mood: Mood.happy, loggedAt: _yesterdayNoon),
        ];
      final container = ProviderContainer(overrides: [
        moodRepositoryProvider.overrideWithValue(repo),
      ]);
      addTearDown(container.dispose);
      await container.read(moodEntriesProvider.notifier).load();
      expect(container.read(todayMoodProvider), Mood.sad);
    });

    test('todayMoodProvider is null when nothing is logged today', () async {
      final repo = _FakeMoodRepo()
        ..entries = [MoodEntry(mood: Mood.happy, loggedAt: _yesterdayNoon)];
      final container = ProviderContainer(overrides: [
        moodRepositoryProvider.overrideWithValue(repo),
      ]);
      addTearDown(container.dispose);
      await container.read(moodEntriesProvider.notifier).load();
      expect(container.read(todayMoodProvider), isNull);
    });
  });

  group('coping library', () {
    testWidgets('lists the three tools with today counts and opens one',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'coping_completions_v1':
            '{"breathing|${_dayKey(_todayNoon)}": 2}',
      });
      await tester.pumpWidget(const ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CopingLibraryScreen(),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Box breathing'), findsOneWidget);
      expect(find.text('5-4-3-2-1 grounding'), findsOneWidget);
      expect(find.text('Thought record'), findsOneWidget);
      expect(find.text('2× today'), findsOneWidget);

      await tester.tap(find.text('Box breathing'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Finish session'), findsOneWidget);
    });

    testWidgets('support banner appears for a low mood and opens the library',
        (tester) async {
      _seedMoodEntries([
        MoodEntry(mood: Mood.sad, loggedAt: _todayNoon),
      ]);
      await tester.pumpWidget(const ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MoodHomeScreen(),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Rough day?'), findsOneWidget);

      await tester.tap(find.text('Open tools'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Coping tools'), findsOneWidget);
    });

    testWidgets('support banner stays hidden for a good mood', (tester) async {
      _seedMoodEntries([
        MoodEntry(mood: Mood.happy, loggedAt: _todayNoon),
      ]);
      await tester.pumpWidget(const ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MoodHomeScreen(),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Rough day?'), findsNothing);
    });

    testWidgets('support banner can be dismissed for the session',
        (tester) async {
      _seedMoodEntries([
        MoodEntry(mood: Mood.awful, loggedAt: _todayNoon),
      ]);
      await tester.pumpWidget(const ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MoodHomeScreen(),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Rough day?'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close).first);
      await tester.pumpAndSettle();
      expect(find.text('Rough day?'), findsNothing);
    });
  });

  group('breathing screen', () {
    testWidgets('shows the phase and records a finished session',
        (tester) async {
      final repo = _FakeCopingRepository();
      await tester.pumpWidget(ProviderScope(
        overrides: [copingRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BreathingScreen(),
        ),
      ));
      await tester.pump();

      expect(find.text('Breathe in'), findsOneWidget);
      expect(find.text('Round 1 of 4'), findsOneWidget);

      await tester.tap(find.text('Finish session'));
      await tester.pump();

      expect(
          repo.counts['breathing|${_dayKey(DateTime.now())}'], 1);
      expect(find.text('Session complete'), findsOneWidget);
      expect(find.text('Session complete — nice work.'), findsOneWidget);
    });

    testWidgets('auto-completes after four rounds', (tester) async {
      final repo = _FakeCopingRepository();
      await tester.pumpWidget(ProviderScope(
        overrides: [copingRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BreathingScreen(),
        ),
      ));
      await tester.pump();

      // 4 rounds × 16s per cycle; pump past it in 1s steps so every wrap
      // is observed by the animation listener.
      for (var i = 0; i < 70; i++) {
        await tester.pump(const Duration(seconds: 1));
      }

      expect(find.text('Session complete'), findsOneWidget);
      expect(repo.counts['breathing|${_dayKey(DateTime.now())}'], 1);
    });
  });

  group('grounding screen', () {
    testWidgets('records completion when all five senses are checked',
        (tester) async {
      final repo = _FakeCopingRepository();
      await tester.pumpWidget(ProviderScope(
        overrides: [copingRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: GroundingScreen(),
        ),
      ));
      await tester.pumpAndSettle();

      final tiles = find.byType(CheckboxListTile);
      expect(tiles, findsNWidgets(5));
      for (final tile in tiles.evaluate()) {
        await tester.tap(find.byWidget(tile.widget));
        await tester.pump();
      }

      await tester.tap(find.text('Complete'));
      await tester.pump();

      expect(repo.counts['grounding|${_dayKey(DateTime.now())}'], 1);
      expect(find.text('Completed'), findsOneWidget);
      expect(find.text('Grounding complete — welcome back.'), findsOneWidget);
    });
  });

  group('thought record screen', () {
    testWidgets('saves, links to today\'s log, and lists the record',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      _seedMoodEntries([
        MoodEntry(mood: Mood.sad, loggedAt: _todayNoon),
      ]);
      await tester.pumpWidget(const ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ThoughtRecordScreen(),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Save record'), findsOneWidget);

      await tester.enterText(
          find.widgetWithText(TextField, 'The thought *'),
          'Everyone hates me at work.');
      await tester.enterText(
          find.widgetWithText(TextField, 'A balanced thought *'),
          'One rough meeting is not everyone\'s opinion.');
      await tester.pump();
      await tester.tap(find.text('Save record'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('Saved to your thought journal.'), findsOneWidget);
      expect(find.text('Recent records'), findsOneWidget);
      expect(
          find.textContaining('One rough meeting is not everyone'),
          findsWidgets);

      // The record itself persisted.
      final prefs = await SharedPreferences.getInstance();
      final decoded =
          jsonDecode(prefs.getString('coping_thought_records_v1')!) as List;
      expect(decoded, hasLength(1));
      expect((decoded.first as Map)['balanced'],
          contains('rough meeting'));

      // And it is linked into today's entry note (debounced save flushed).
      final entries =
          MoodEntrySerializers.decode(prefs.getString('mood_entries_v1'));
      expect(entries.single.note, contains('Coping — balanced thought'));
    });
  });
}