import '../models/mood.dart';

/// Pull/push boundary for the sync engine: offline-first write queue,
/// last-writer-wins per entry by `updatedAt`, tombstones for deletes,
/// idempotent retries.
///
/// Local-only mode uses [NoOpSyncBackend]; the Supabase-backed implementation
/// lands with the first cloud project (PHASES.md Phase 2).
abstract interface class SyncBackend {
  bool get isEnabled;

  /// Remote changes since [since] (the local cursor). `SyncPullResult.empty`
  /// uses the epoch, which means "full pull".
  Future<SyncPullResult> pull({required DateTime since});

  /// Upload local changes and deletion tombstones. Must be idempotent —
  /// retries of the same payload are the norm, not the exception.
  Future<void> push({
    required List<MoodEntry> changedEntries,
    required Map<String, DateTime> tombstones,
  });
}

/// One page of remote changes plus the server clock for the next cursor.
class SyncPullResult {
  const SyncPullResult({
    required this.entries,
    required this.tombstones,
    required this.serverTime,
  });

  final List<MoodEntry> entries;

  /// Id → deletion time; deletions converge when merged with `updatedAt`.
  final Map<String, DateTime> tombstones;

  final DateTime serverTime;

  /// Epoch cursor = nothing known remotely yet.
  static final SyncPullResult empty = SyncPullResult(
    entries: const [],
    tombstones: const {},
    serverTime: DateTime.fromMillisecondsSinceEpoch(0),
  );
}

/// Local-only mode: no cloud, nothing to pull or push.
class NoOpSyncBackend implements SyncBackend {
  const NoOpSyncBackend();

  @override
  bool get isEnabled => false;

  @override
  Future<SyncPullResult> pull({required DateTime since}) async =>
      SyncPullResult.empty;

  @override
  Future<void> push({
    required List<MoodEntry> changedEntries,
    required Map<String, DateTime> tombstones,
  }) async {}
}