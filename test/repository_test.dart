import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:moodiary/data/app_settings_repository.dart';
import 'package:moodiary/data/auth_backend.dart';
import 'package:moodiary/data/goal_repository.dart';
import 'package:moodiary/data/mood_repository.dart';
import 'package:moodiary/data/sync_backend.dart';
import 'package:moodiary/models/goal.dart';
import 'package:moodiary/models/mood.dart';
import 'package:moodiary/models/mood_entry_serializers.dart';
import 'package:moodiary/state/mood_entries_provider.dart';

/// Lets the notifier's 400ms debounced save (and async loads) settle.
Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 500));

void main() {
  group('MoodEntry ids and sync fields', () {
    test('new entries get unique UUID v4 ids', () {
      final uuid = RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');
      final a = MoodEntry(mood: Mood.happy, loggedAt: DateTime.now());
      final b = MoodEntry(mood: Mood.happy, loggedAt: DateTime.now());
      expect(a.id, matches(uuid));
      expect(b.id, matches(uuid));
      expect(a.id, isNot(b.id));
    });

    test('updatedAt defaults to loggedAt; deletedAt starts null', () {
      final now = DateTime.now();
      final entry = MoodEntry(mood: Mood.good, loggedAt: now);
      expect(entry.updatedAt, now);
      expect(entry.deletedAt, isNull);
      expect(entry.isDeleted, isFalse);
    });
  });

  group('MoodEntrySerializers v2', () {
    test('round-trips updatedAt and deletedAt', () {
      final loggedAt = DateTime.fromMillisecondsSinceEpoch(1717000000000);
      final deletedAt = loggedAt.add(const Duration(hours: 1));
      final entry = MoodEntry.restore(
        id: 'x',
        mood: Mood.good,
        loggedAt: loggedAt,
        updatedAt: deletedAt,
        deletedAt: deletedAt,
      );

      final back = MoodEntrySerializers.encode([entry]);
      final decoded = MoodEntrySerializers.decode(back).single;
      expect(decoded.id, 'x');
      expect(decoded.updatedAt, deletedAt);
      expect(decoded.deletedAt, deletedAt);
      expect(decoded.isDeleted, isTrue);
    });

    test('v1 payloads decode with updatedAt falling back to loggedAt', () {
      const v1 =
          '[{"id":"1","mood":"happy","loggedAt":1717000000000,"triggers":[]}]';
      final entry = MoodEntrySerializers.decode(v1).single;
      expect(
        entry.updatedAt,
        DateTime.fromMillisecondsSinceEpoch(1717000000000),
      );
      expect(entry.deletedAt, isNull);
    });
  });

  group('SharedPreferences repositories', () {
    test('mood repository round-trips entries and tombstones', () async {
      SharedPreferences.setMockInitialValues({});
      // Millisecond-precision: the wire format stores epoch millis.
      final loggedAt = DateTime.fromMillisecondsSinceEpoch(
          DateTime.now().millisecondsSinceEpoch);
      final entry = MoodEntry(mood: Mood.sad, loggedAt: loggedAt, note: 'x');
      final deletedAt =
          DateTime.fromMillisecondsSinceEpoch(loggedAt.millisecondsSinceEpoch + 5000);
      final writer = SharedPrefsMoodRepository();
      await writer.saveEntries([entry]);
      await writer.saveTombstones({'dead-id': deletedAt});

      // A fresh repository instance simulates an app restart.
      final repo = SharedPrefsMoodRepository();
      final loaded = await repo.loadEntries();
      expect(loaded.single.id, entry.id);
      expect(loaded.single.note, 'x');
      expect(loaded.single.updatedAt, entry.updatedAt);
      expect(await repo.loadTombstones(), {'dead-id': deletedAt});
    });

    test('goal repository round-trips', () async {
      SharedPreferences.setMockInitialValues({});
      final goal =
          const Goal().copyWith(lastLoggedDateKey: '2026-12-14');
      await SharedPrefsGoalRepository().saveGoal(goal);

      final loaded = await SharedPrefsGoalRepository().loadGoal();
      expect(loaded.lastLoggedDateKey, '2026-12-14');
    });

    test('app settings repository round-trips theme and onboarding',
        () async {
      SharedPreferences.setMockInitialValues({});
      final writer = SharedPrefsAppSettingsRepository();
      await writer.saveThemeMode(ThemeMode.dark);
      await writer.saveOnboardingDone();

      final repo = SharedPrefsAppSettingsRepository();
      expect(await repo.loadThemeMode(), ThemeMode.dark);
      expect(await repo.loadOnboardingDone(), isTrue);
    });
  });

  group('notifier tombstones', () {
    test('removeEntry tombstones the id across restarts', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(moodEntriesProvider.notifier);
      notifier.log(Mood.sad, null);
      final entry = container.read(moodEntriesProvider).single;
      await _settle();

      notifier.removeEntry(entry.id);
      await _settle();

      final restarted = ProviderContainer();
      addTearDown(restarted.dispose);
      restarted.read(moodEntriesProvider.notifier);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(restarted.read(moodEntriesProvider), isEmpty);

      final repo = SharedPrefsMoodRepository();
      expect((await repo.loadTombstones()).keys, {entry.id});
      expect(await repo.loadEntries(), isEmpty);
    });

    test('undo (addEntry) clears the tombstone so the entry survives',
        () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(moodEntriesProvider.notifier);
      notifier.log(Mood.happy, null);
      final entry = container.read(moodEntriesProvider).single;
      await _settle();

      notifier.removeEntry(entry.id);
      await _settle();
      notifier.addEntry(entry);
      await _settle();

      expect(await SharedPrefsMoodRepository().loadTombstones(), isEmpty);
      expect(container.read(moodEntriesProvider).single.id, entry.id);
    });

    test('restoreAll drops deleted entries and stale tombstones', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(moodEntriesProvider.notifier);
      final now = DateTime.now();
      final live =
          MoodEntry.restore(id: 'a', mood: Mood.good, loggedAt: now);
      final gone = MoodEntry.restore(
        id: 'b',
        mood: Mood.neutral,
        loggedAt: now,
        deletedAt: now,
      );

      notifier.restoreAll([live, gone]);
      await _settle();

      final state = container.read(moodEntriesProvider);
      expect(state.map((e) => e.id), ['a']);
      expect(await SharedPrefsMoodRepository().loadTombstones(), isEmpty);
    });
  });

  group('cloud backends (local-only mode)', () {
    test('local-only auth is signed out and rejects sign-in', () async {
      const auth = LocalOnlyAuthBackend();
      expect(auth.currentStatus, AuthStatus.signedOut);
      expect(auth.userId, isNull);
      await expectLater(
          auth.sendEmailOtp('someone@example.com'),
          throwsA(isA<UnsupportedError>()));
      await expectLater(
          auth.signInWithGoogle(), throwsUnsupportedError);
      await expectLater(auth.signInWithApple(), throwsUnsupportedError);
      await auth.signOut();
      await auth.deleteAccount();
    });

    test('noop sync stays disabled and pulls empty', () async {
      const sync = NoOpSyncBackend();
      expect(sync.isEnabled, isFalse);
      final result = await sync
          .pull(since: DateTime.fromMillisecondsSinceEpoch(0));
      expect(result.entries, isEmpty);
      expect(result.tombstones, isEmpty);
      await sync.push(changedEntries: const [], tombstones: const {});
    });
  });
}