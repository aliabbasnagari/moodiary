import 'package:flutter_test/flutter_test.dart';

import 'package:moodiary/data/in_memory_sync_backend.dart';
import 'package:moodiary/data/mood_repository.dart';
import 'package:moodiary/data/sync_backend.dart';
import 'package:moodiary/data/sync_engine.dart';
import 'package:moodiary/models/mood.dart';

/// In-memory [MoodRepository] — one instance per simulated device.
class _MemRepo implements MoodRepository {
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

final DateTime _t0 = DateTime.now();

/// A fixed point in the recent past — smaller seconds = newer.
DateTime _ago(int seconds) => _t0.subtract(Duration(seconds: seconds));

MoodEntry _entry(String id, Mood mood, DateTime at) => MoodEntry.restore(
      id: id,
      mood: mood,
      loggedAt: at,
      updatedAt: at,
    );

void main() {
  group('SyncEngine', () {
    test('two devices converge in one cycle each', () async {
      final backend = InMemorySyncBackend();
      final repoA = _MemRepo();
      final repoB = _MemRepo();
      final engineA = SyncEngine(backend: backend, repository: repoA);
      final engineB = SyncEngine(backend: backend, repository: repoB);

      repoA.entries = [_entry('a1', Mood.happy, _ago(10))];

      await engineA.syncOnce();
      final resultB = await engineB.syncOnce();

      expect(resultB.pulled, 1);
      expect(repoB.entries.map((e) => e.id), ['a1']);
    });

    test('offline writes converge on the next sync', () async {
      final backend = InMemorySyncBackend();
      final repoA = _MemRepo();
      final repoB = _MemRepo();
      final engineA = SyncEngine(backend: backend, repository: repoA);
      final engineB = SyncEngine(backend: backend, repository: repoB);

      // B syncs first with an empty server.
      await engineB.syncOnce();

      // A logs *after* B's sync (stamped now, like a real log) and syncs.
      repoA.entries = [_entry('a1', Mood.sad, DateTime.now())];
      await engineA.syncOnce();

      // B comes back online.
      await engineB.syncOnce();
      expect(repoB.entries.map((e) => e.id), ['a1']);
    });

    test('concurrent edits: newer updatedAt wins on both devices', () async {
      final backend = InMemorySyncBackend()
        ..seed(entries: [_entry('x', Mood.good, _ago(10))]);
      final repoA = _MemRepo()..entries = [_entry('x', Mood.good, _ago(10))];
      final repoB = _MemRepo()..entries = [_entry('x', Mood.good, _ago(10))];
      final engineA = SyncEngine(backend: backend, repository: repoA);
      final engineB = SyncEngine(backend: backend, repository: repoB);

      // A edits more recently (1s ago) than B (4s ago).
      repoA.entries = [_entry('x', Mood.happy, _ago(1))];
      repoB.entries = [_entry('x', Mood.neutral, _ago(4))];

      await engineA.syncOnce();
      await engineB.syncOnce();

      expect(repoA.entries.single.mood, Mood.happy);
      expect(repoB.entries.single.mood, Mood.happy);
      expect(repoB.entries.single.updatedAt, _ago(1));
    });

    test('deletes converge and never resurrect', () async {
      final shared = _entry('x', Mood.good, _ago(10));
      final backend = InMemorySyncBackend()..seed(entries: [shared]);
      final repoA = _MemRepo()..entries = [shared];
      final repoB = _MemRepo()..entries = [shared];
      final engineA = SyncEngine(backend: backend, repository: repoA);
      final engineB = SyncEngine(backend: backend, repository: repoB);

      // A deletes (recently) and syncs.
      repoA.entries = const [];
      repoA.tombstones = {'x': _ago(1)};
      await engineA.syncOnce();

      // B syncs: the delete lands and stays deleted.
      await engineB.syncOnce();
      expect(repoB.entries, isEmpty);
      expect(repoB.tombstones.keys, {'x'});

      await engineB.syncOnce();
      expect(repoB.entries, isEmpty);
    });

    test('undo resurrects an entry across devices', () async {
      final shared = _entry('x', Mood.good, _ago(10));
      final backend = InMemorySyncBackend()..seed(entries: [shared]);
      final repoA = _MemRepo()..entries = [shared];
      final repoB = _MemRepo()..entries = [shared];
      final engineA = SyncEngine(backend: backend, repository: repoA);
      final engineB = SyncEngine(backend: backend, repository: repoB);

      // A deletes and syncs the tombstone.
      repoA.entries = const [];
      repoA.tombstones = {'x': _ago(1)};
      await engineA.syncOnce();

      // A undoes — like the notifier, the restored entry is stamped "now",
      // which is newer than both the delete and A's sync cursor.
      repoA.entries = [_entry('x', Mood.good, DateTime.now())];
      repoA.tombstones = const {};
      await engineA.syncOnce();

      await engineB.syncOnce();
      expect(repoB.entries.map((e) => e.id), ['x']);
      expect(repoB.tombstones, isEmpty);
    });

    test('a stale tombstone never re-deletes a newer merged entry', () async {
      // B edited x at 3s ago; A's delete of x is older (5s ago).
      final newer = _entry('x', Mood.happy, _ago(3));
      final backend = InMemorySyncBackend()..seed(entries: [newer]);
      final repoA = _MemRepo()
        ..entries = const []
        ..tombstones = {'x': _ago(5)};
      final repoB = _MemRepo()..entries = [newer];
      final engineA = SyncEngine(backend: backend, repository: repoA);
      final engineB = SyncEngine(backend: backend, repository: repoB);

      await engineA.syncOnce();
      await engineB.syncOnce();

      // B's newer edit survives A's stale delete, on both devices.
      expect(repoA.entries.single.id, 'x');
      expect(repoA.entries.single.mood, Mood.happy);
      expect(repoA.tombstones, isEmpty);
      expect(repoB.entries.single.mood, Mood.happy);
    });

    test('syncing twice with no changes is a no-op', () async {
      final backend = InMemorySyncBackend();
      final repo = _MemRepo()..entries = [_entry('a1', Mood.happy, _ago(10))];
      final engine = SyncEngine(backend: backend, repository: repo);

      final first = await engine.syncOnce();
      expect(first.pushed, 1);

      final second = await engine.syncOnce();
      expect(second.pulled, 0);
      expect(second.pushed, 0);
      expect(repo.entries.single.id, 'a1');
    });

    test('disabled backend skips everything (local-only mode)', () async {
      const backend = NoOpSyncBackend();
      final repo = _MemRepo()..entries = [_entry('a1', Mood.happy, _ago(10))];
      final engine = SyncEngine(backend: backend, repository: repo);

      final result = await engine.syncOnce();
      expect(result.skipped, isTrue);
      expect(engine.cursor, DateTime.fromMillisecondsSinceEpoch(0));
      expect(repo.entries.single.id, 'a1');
      expect(repo.tombstones, isEmpty);
    });
  });
}