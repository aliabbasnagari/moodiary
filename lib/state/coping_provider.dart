import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/coping_repository.dart';
import '../data/repositories_provider.dart';
import '../models/coping.dart';

/// Tracks coping-tool completions for today.
///
/// Counts load once per app launch; a session counts when the user
/// finishes a tool, not when they open it.
class CopingNotifier extends StateNotifier<Map<CopingTool, int>> {
  CopingNotifier(this._repository) : super(const {}) {
    _load();
  }

  final CopingRepository _repository;

  Future<void> _load() async {
    final today = DateTime.now();
    final counts = <CopingTool, int>{};
    for (final tool in CopingTool.values) {
      counts[tool] = await _repository.completions(tool, today);
    }
    if (mounted) state = counts;
  }

  /// Records one completed session of [tool].
  Future<void> record(CopingTool tool) async {
    final now = DateTime.now();
    state = {...state, tool: (state[tool] ?? 0) + 1};
    await _repository.recordCompletion(tool, now);
  }
}

final copingProvider =
    StateNotifierProvider<CopingNotifier, Map<CopingTool, int>>(
  (ref) => CopingNotifier(ref.watch(copingRepositoryProvider)),
);

/// The saved thought records, newest first.
final thoughtRecordsProvider = FutureProvider<List<ThoughtRecord>>((ref) {
  return ref.watch(copingRepositoryProvider).loadThoughtRecords();
});