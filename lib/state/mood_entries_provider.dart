import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/mood_repository.dart';
import '../data/repositories_provider.dart';
import '../models/mood.dart';
import '../models/trigger.dart';
import 'goals_provider.dart';

/// Holds the user's logged moods.
///
/// All persistence goes through [MoodRepository] (today: SharedPreferences,
/// local-only) so sync can layer on without touching this notifier or the
/// UI. Writes are debounced before hitting storage.
///
/// The exposed state contains only live entries; deleted ids are kept as
/// tombstones inside the repository so deletes can converge across devices.
class MoodEntriesNotifier extends StateNotifier<List<MoodEntry>> {
  MoodEntriesNotifier(this._ref, this._repository) : super(const []) {
    load();
  }

  final Ref _ref;
  final MoodRepository _repository;
  Timer? _saveTimer;
  bool _loading = true;
  Map<String, DateTime> _tombstones = const {};

  /// Restores previously saved entries from storage.
  Future<void> load() async {
    try {
      final entries = await _repository.loadEntries();
      final tombstones = await _repository.loadTombstones();
      if (!mounted) return;
      _tombstones = tombstones;
      if (entries.isNotEmpty) {
        state = [
          for (final entry in entries)
            if (!entry.isDeleted) entry,
        ];
      }
    } catch (_) {
      // Storage unavailable (e.g. early startup) — stay in-memory.
    } finally {
      if (mounted) _loading = false;
    }
  }

  /// Whether the initial load from storage has completed.
  bool get isLoading => _loading;

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), _persist);
  }

  Future<void> _persist() async {
    try {
      await _repository.saveEntries(state);
      await _repository.saveTombstones(_tombstones);
    } catch (_) {
      // Ignore write failures; in-memory state remains valid.
    }
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    super.dispose();
  }

  void log(
    Mood mood,
    String? note, {
    String? promptResponse,
    List<Trigger> triggers = const [],
  }) {
    final entry = MoodEntry(
      mood: mood,
      loggedAt: DateTime.now(),
      note: note,
      promptResponse: promptResponse,
      triggers: triggers,
    );
    // Newest first — that's how the timeline reads.
    state = [entry, ...state];
    _scheduleSave();
    _ref.read(goalsProvider.notifier).markLoggedToday();
  }

  void updateEntry(MoodEntry updated) {
    final now = DateTime.now();
    state = [
      for (final entry in state)
        if (entry.id == updated.id)
          updated.copyWith(updatedAt: now)
        else
          entry,
    ];
    _scheduleSave();
  }

  void removeEntry(String id) {
    state = [
      for (final entry in state)
        if (entry.id != id) entry,
    ];
    _tombstones = {..._tombstones, id: DateTime.now()};
    _scheduleSave();
  }

  /// Re-inserts a previously removed entry (used by the snackbar "Undo").
  ///
  /// The restored copy is stamped "now" so the resurrection beats any
  /// older tombstone during sync.
  void addEntry(MoodEntry entry) {
    final revived = entry.copyWith(updatedAt: DateTime.now());
    state = [...state, revived]
      ..sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
    if (_tombstones.containsKey(entry.id)) {
      _tombstones = Map.of(_tombstones)..remove(entry.id);
    }
    _scheduleSave();
  }

  /// Replaces all entries with [entries] — used by backup restore.
  ///
  /// Returns the previous list so the caller can offer Undo.
  List<MoodEntry> restoreAll(List<MoodEntry> entries) {
    final previous = state;
    final live = [
      for (final entry in entries)
        if (!entry.isDeleted) entry,
    ]..sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
    state = live;
    // Restored entries must not be re-deleted by a stale tombstone.
    final restoredIds = live.map((e) => e.id).toSet();
    _tombstones = Map.of(_tombstones)
      ..removeWhere((id, _) => restoredIds.contains(id));
    _scheduleSave();
    return previous;
  }

  void clear() {
    state = const [];
    _tombstones = const {};
    _scheduleSave();
  }
}

final moodEntriesProvider =
    StateNotifierProvider<MoodEntriesNotifier, List<MoodEntry>>(
  (ref) => MoodEntriesNotifier(ref, ref.watch(moodRepositoryProvider)),
);

/// The most recent 7 entries, in newest-first order.
final recentMoodEntriesProvider = Provider<List<MoodEntry>>((ref) {
  final all = ref.watch(moodEntriesProvider);
  return all.take(7).toList(growable: false);
});

/// The newest mood logged today, or null if nothing was logged today.
///
/// Entries are kept newest-first, so the first entry from today wins.
final todayMoodProvider = Provider<Mood?>((ref) {
  final now = DateTime.now();
  for (final entry in ref.watch(moodEntriesProvider)) {
    final at = entry.loggedAt;
    if (at.year == now.year && at.month == now.month && at.day == now.day) {
      return entry.mood;
    }
  }
  return null;
});