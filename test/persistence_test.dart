import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:moodiary/models/goal.dart';
import 'package:moodiary/models/mood.dart';
import 'package:moodiary/models/mood_entry_serializers.dart';
import 'package:moodiary/models/trigger.dart';
import 'package:moodiary/state/mood_entries_provider.dart';

void main() {
  group('MoodEntrySerializers', () {
    test('round-trips every field', () {
      final entry = MoodEntry(
        mood: Mood.sad,
        loggedAt: DateTime(2026, 3, 15, 9, 30),
        note: 'tough day',
        promptResponse: 'went for a walk',
        triggers: [Trigger.work, Trigger.health],
      );

      final decoded =
          MoodEntrySerializers.decode(MoodEntrySerializers.encode([entry]));

      expect(decoded, hasLength(1));
      final restored = decoded.single;
      expect(restored.id, entry.id);
      expect(restored.mood, Mood.sad);
      expect(restored.loggedAt, entry.loggedAt);
      expect(restored.note, 'tough day');
      expect(restored.promptResponse, 'went for a walk');
      expect(restored.triggers, [Trigger.work, Trigger.health]);
    });

    test('omits null note and promptResponse from the wire format', () {
      final raw = MoodEntrySerializers.encode([
        MoodEntry(mood: Mood.good, loggedAt: DateTime(2026, 1, 2)),
      ]);
      expect(raw.contains('"note"'), isFalse);
      expect(raw.contains('"promptResponse"'), isFalse);
    });

    test('decodes null, empty, malformed, and non-list input as empty', () {
      expect(MoodEntrySerializers.decode(null), isEmpty);
      expect(MoodEntrySerializers.decode(''), isEmpty);
      expect(MoodEntrySerializers.decode('not json'), isEmpty);
      expect(MoodEntrySerializers.decode('{"id": "1"}'), isEmpty);
    });

    test('falls back to neutral for an unknown mood name', () {
      final decoded = MoodEntrySerializers.decode(
          '[{"id": "a", "mood": "bogus", "loggedAt": 1717000000000}]');
      expect(decoded.single.mood, Mood.neutral);
    });

    test('falls back to sleep for an unknown trigger name', () {
      final decoded = MoodEntrySerializers.decode(
          '[{"id": "a", "mood": "happy", "loggedAt": 1717000000000, "triggers": ["bogus"]}]');
      expect(decoded.single.triggers, [Trigger.sleep]);
    });

    test('generates an id when the stored entry has none', () {
      final decoded = MoodEntrySerializers.decode(
          '[{"mood": "happy", "loggedAt": 1717000000000}]');
      expect(decoded.single.id, isNotEmpty);
    });

    test('skips list items that are not objects', () {
      final decoded = MoodEntrySerializers.decode(
          '[42, {"id": "a", "mood": "happy", "loggedAt": 1717000000000}]');
      expect(decoded, hasLength(1));
      expect(decoded.single.id, 'a');
    });
  });

  group('MoodEntriesNotifier', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('log() keeps entries newest-first and records triggers', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(moodEntriesProvider.notifier);

      notifier.log(Mood.happy, 'first note');
      notifier.log(Mood.sad, 'second note', triggers: [Trigger.sleep]);

      final state = container.read(moodEntriesProvider);
      expect(state, hasLength(2));
      expect(state.first.mood, Mood.sad);
      expect(state.first.triggers, [Trigger.sleep]);
      expect(state.last.note, 'first note');
    });

    test('persists entries to storage after the debounce window', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(moodEntriesProvider.notifier).log(Mood.happy, 'persisted note');
      await Future<void>.delayed(const Duration(milliseconds: 600));

      final prefs = await SharedPreferences.getInstance();
      final saved =
          MoodEntrySerializers.decode(prefs.getString('mood_entries_v1'));
      expect(saved, hasLength(1));
      expect(saved.single.note, 'persisted note');
      expect(saved.single.mood, Mood.happy);
    });

    test('logging marks the goal as touched today', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(moodEntriesProvider.notifier).log(Mood.good, 'goal check');
      await Future<void>.delayed(const Duration(milliseconds: 600));

      final prefs = await SharedPreferences.getInstance();
      final goal = Goal.decode(prefs.getString('mood_goal_v1'));
      expect(goal.lastLoggedDateKey, dayKeyOf(DateTime.now()));
    });

    test('entries survive an app restart (fresh container reloads storage)',
        () async {
      final first = ProviderContainer();
      first.read(moodEntriesProvider.notifier).log(Mood.happy, 'survivor',
          triggers: [Trigger.exercise]);
      await Future<void>.delayed(const Duration(milliseconds: 600));
      first.dispose();

      final second = ProviderContainer();
      addTearDown(second.dispose);
      await second.read(moodEntriesProvider.notifier).load();

      final restored = second.read(moodEntriesProvider);
      expect(restored, hasLength(1));
      expect(restored.single.note, 'survivor');
      expect(restored.single.mood, Mood.happy);
      expect(restored.single.triggers, [Trigger.exercise]);
    });

    test('updateEntry, removeEntry, addEntry, and clear keep newest-first order',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(moodEntriesProvider.notifier);

      final now = DateTime.now();
      final fresh =
          MoodEntry.restore(id: 'fresh', mood: Mood.happy, loggedAt: now);
      final old = MoodEntry.restore(
          id: 'old',
          mood: Mood.good,
          loggedAt: now.subtract(const Duration(hours: 2)));
      notifier.state = [fresh, old];

      notifier.updateEntry(old.copyWith(mood: Mood.awful, note: 'edited'));
      var state = container.read(moodEntriesProvider);
      expect(state.first.id, 'fresh');
      expect(state.last.id, 'old');
      expect(state.last.mood, Mood.awful);
      expect(state.last.note, 'edited');

      notifier.removeEntry('fresh');
      expect(container.read(moodEntriesProvider).map((e) => e.id), ['old']);

      notifier.addEntry(fresh);
      expect(
          container.read(moodEntriesProvider).map((e) => e.id), ['fresh', 'old']);

      notifier.clear();
      expect(container.read(moodEntriesProvider), isEmpty);
    });
  });

  group('Goal', () {
    test('round-trips through encode/decode', () {
      const goal = Goal(
        type: GoalType.weekly,
        dailyTarget: 2,
        weeklyTarget: 7,
        lastLoggedDateKey: '2026-12-1',
      );
      final decoded = Goal.decode(goal.encode());
      expect(decoded.type, GoalType.weekly);
      expect(decoded.dailyTarget, 2);
      expect(decoded.weeklyTarget, 7);
      expect(decoded.lastLoggedDateKey, '2026-12-1');
    });

    test('decode falls back to defaults for null and malformed input', () {
      expect(Goal.decode(null).dailyTarget, 1);
      expect(Goal.decode('').weeklyTarget, 5);
      expect(Goal.decode('not json').type, GoalType.daily);
    });
  });
}