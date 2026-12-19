import '../models/mood.dart';
import 'sync_backend.dart';

/// In-memory [SyncBackend] for tests, dev builds, and multi-device
/// simulation. Never ships to production — the real backend is Supabase
/// (see [AuthBackend]/PHASES.md Phase 2).
///
/// Storage rules (mirroring what a real backend must guarantee):
/// - Entries are keyed by id; pushes are idempotent and deduplicated.
/// - Last-writer-wins per entry by `updatedAt`.
/// - Tombstones delete entries; an explicitly pushed newer entry resurrects
///   its id (undo must survive sync).
class InMemorySyncBackend implements SyncBackend {
  InMemorySyncBackend({this.isEnabled = true});

  @override
  final bool isEnabled;

  final Map<String, MoodEntry> _entries = {};
  final Map<String, DateTime> _tombstones = {};
  DateTime _serverTime = DateTime.fromMillisecondsSinceEpoch(0);

  /// Everything the server currently holds (test introspection).
  Map<String, MoodEntry> get entries => Map.unmodifiable(_entries);

  /// Test/dev: seed the server as if another device had pushed it.
  void seed({
    List<MoodEntry> entries = const [],
    Map<String, DateTime> tombstones = const {},
  }) {
    for (final entry in entries) {
      _entries[entry.id] = entry;
    }
    _tombstones.addAll(tombstones);
    _serverTime = DateTime.now();
  }

  @override
  Future<SyncPullResult> pull({required DateTime since}) async {
    _serverTime = DateTime.now();
    return SyncPullResult(
      entries: [
        // Inclusive filter: a push stamped with the same tick as a previous
        // pull's cursor must not be stranded (coarse clocks make ties real).
        for (final entry in _entries.values)
          if (!entry.updatedAt.isBefore(since)) entry,
      ],
      tombstones: {..._tombstones},
      serverTime: _serverTime,
    );
  }

  @override
  Future<void> push({
    required List<MoodEntry> changedEntries,
    required Map<String, DateTime> tombstones,
  }) async {
    _tombstones.addAll(tombstones);
    for (final id in tombstones.keys) {
      _entries.remove(id);
    }
    for (final entry in changedEntries) {
      final existing = _entries[entry.id];
      if (existing == null || entry.updatedAt.isAfter(existing.updatedAt)) {
        _entries[entry.id] = entry;
        // A newer explicit push resurrects the id (undo).
        _tombstones.remove(entry.id);
      }
    }
    _serverTime = DateTime.now();
  }
}