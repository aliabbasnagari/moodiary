import '../models/mood.dart';
import 'mood_repository.dart';
import 'sync_backend.dart';

/// Outcome of one [SyncEngine.syncOnce] cycle.
class SyncCycleResult {
  const SyncCycleResult({
    required this.pulled,
    required this.pushed,
    this.skipped = false,
  });

  /// Entries the server returned (including ones already known).
  final int pulled;

  /// Local entries newer than the cursor that were pushed.
  final int pushed;

  /// True when the backend is disabled (local-only mode): nothing ran.
  final bool skipped;
}

/// Offline-first sync engine: pull remote changes, merge with the local
/// store, persist the merge, then push local changes.
///
/// Merge rules (skeleton semantics, encoded in tests):
/// - Per entry id, the copy with the newer `updatedAt` wins
///   (last-writer-wins), on both pull and push.
/// - Deletes carry timestamps too: the last *action* wins — a delete beats
///   an older version of the entry, a newer edit (e.g. undo) beats an older
///   delete. Tombstones are pushed until they lose, so deletes converge and
///   resurrections survive.
/// - Cycles are idempotent: syncing twice with no changes is a no-op.
/// - A disabled backend short-circuits everything — the local-only,
///   no-account experience is untouched.
///
/// The cursor lives in memory for now; persisting it (and hooking cycles to
/// app foreground/resume) lands with the real Supabase backend.
class SyncEngine {
  SyncEngine({required this.backend, required this.repository});

  final SyncBackend backend;
  final MoodRepository repository;

  DateTime _cursor = DateTime.fromMillisecondsSinceEpoch(0);

  /// Remote changes already merged in; epoch = full pull on first cycle.
  DateTime get cursor => _cursor;

  Future<SyncCycleResult> syncOnce() async {
    if (!backend.isEnabled) {
      return const SyncCycleResult(pulled: 0, pushed: 0, skipped: true);
    }

    final pull = await backend.pull(since: _cursor);
    final localEntries = await repository.loadEntries();
    final localTombstones = await repository.loadTombstones();

    // Merge: newest updatedAt wins per id.
    final byId = <String, MoodEntry>{
      for (final entry in localEntries) entry.id: entry,
    };
    for (final remote in pull.entries) {
      final existing = byId[remote.id];
      if (existing == null || remote.updatedAt.isAfter(existing.updatedAt)) {
        byId[remote.id] = remote;
      }
    }

    // Last action wins: a deletion beats entries older than it; an entry
    // newer than the deletion (an edit, or an undo) beats the deletion.
    final deletions = {...pull.tombstones, ...localTombstones};
    for (final id in byId.keys.toList(growable: false)) {
      final deletedAt = deletions[id];
      if (deletedAt != null && !byId[id]!.updatedAt.isAfter(deletedAt)) {
        byId.remove(id);
      }
    }

    // Only still-effective deletions are kept/pushed — a resurrected id
    // must not be re-deleted on the next cycle by its stale tombstone.
    final tombstones = <String, DateTime>{};
    for (final deletion in deletions.entries) {
      final entry = byId[deletion.key];
      if (entry == null || !entry.updatedAt.isAfter(deletion.value)) {
        tombstones[deletion.key] = deletion.value;
      }
    }

    final merged = byId.values.toList(growable: false);
    await repository.saveEntries(merged);
    await repository.saveTombstones(tombstones);

    // Push only what the server hasn't seen: local entries at or after the
    // cursor (inclusive — a coarse clock can stamp the same tick twice, and
    // a tied entry must not be stranded), plus the effective tombstone set
    // so deletes converge.
    final changed = [
      for (final entry in localEntries)
        if (!entry.updatedAt.isBefore(_cursor)) entry,
    ];
    await backend.push(changedEntries: changed, tombstones: tombstones);

    if (pull.serverTime.isAfter(_cursor)) _cursor = pull.serverTime;
    return SyncCycleResult(pulled: pull.entries.length, pushed: changed.length);
  }
}