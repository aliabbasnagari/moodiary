import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../data/coping_content.dart';
import '../data/repositories_provider.dart';
import '../l10n/context.dart';
import '../models/coping.dart';
import '../state/coping_provider.dart';
import '../state/mood_entries_provider.dart';
import '../widgets/app_card.dart';

/// A CBT-style thought record: situation → thought → evidence → balanced
/// thought.
///
/// Records live in a small local journal, and — when today's mood log
/// exists — the balanced thought is also appended to that entry's note so
/// the record stays linked to the day it came from.
class ThoughtRecordScreen extends ConsumerStatefulWidget {
  const ThoughtRecordScreen({super.key});

  @override
  ConsumerState<ThoughtRecordScreen> createState() =>
      _ThoughtRecordScreenState();
}

class _ThoughtRecordScreenState extends ConsumerState<ThoughtRecordScreen> {
  final _situation = TextEditingController();
  final _thought = TextEditingController();
  final _evidence = TextEditingController();
  final _balanced = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _situation.dispose();
    _thought.dispose();
    _evidence.dispose();
    _balanced.dispose();
    super.dispose();
  }

  bool get _canSave =>
      _thought.text.trim().isNotEmpty && _balanced.text.trim().isNotEmpty;

  Future<void> _save() async {
    if (!_canSave || _saving) return;
    setState(() => _saving = true);

    final record = ThoughtRecord(
      at: DateTime.now(),
      situation: _situation.text.trim(),
      thought: _thought.text.trim(),
      evidence: _evidence.text.trim(),
      balanced: _balanced.text.trim(),
    );
    await ref.read(copingRepositoryProvider).addThoughtRecord(record);

    // Link the record to today's log when it exists.
    final now = DateTime.now();
    for (final entry in ref.read(moodEntriesProvider)) {
      final at = entry.loggedAt;
      if (at.year == now.year &&
          at.month == now.month &&
          at.day == now.day) {
        final line = 'Coping — balanced thought: ${record.balanced}';
        final note = entry.note;
        ref.read(moodEntriesProvider.notifier).updateEntry(
              entry.copyWith(
                note: (note == null || note.isEmpty) ? line : '$note\n$line',
              ),
            );
        break;
      }
    }

    await ref.read(copingProvider.notifier).record(CopingTool.thoughtRecord);
    ref.invalidate(thoughtRecordsProvider);

    _situation.clear();
    _thought.clear();
    _evidence.clear();
    _balanced.clear();
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.thoughtSaved)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final guide = copingGuides[CopingTool.thoughtRecord]!;
    final records = ref.watch(thoughtRecordsProvider);
    // Warm today's log while the form is open, so a save can link the
    // record to the entry instead of racing the initial load.
    ref.watch(todayMoodProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.thoughtRecord),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Text(
                  guide.intro,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: context.onSurfaceMuted),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _situation,
                  textInputAction: TextInputAction.next,
                  maxLines: 2,
                  minLines: 1,
                  decoration: InputDecoration(
                    labelText: context.l10n.situationLabel,
                    hintText: context.l10n.situationHint,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _thought,
                  textInputAction: TextInputAction.next,
                  maxLines: 2,
                  minLines: 1,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: context.l10n.thoughtLabel,
                    hintText: context.l10n.thoughtHint,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _evidence,
                  textInputAction: TextInputAction.next,
                  maxLines: 2,
                  minLines: 1,
                  decoration: InputDecoration(
                    labelText: context.l10n.evidenceLabel,
                    hintText: context.l10n.evidenceHint,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _balanced,
                  textInputAction: TextInputAction.done,
                  maxLines: 2,
                  minLines: 1,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: context.l10n.balancedLabel,
                    hintText: context.l10n.balancedHint,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _canSave && !_saving ? _save : null,
                  child: Text(_saving
                      ? context.l10n.saving
                      : context.l10n.saveRecord),
                ),
                const SizedBox(height: 24),
                records.maybeWhen(
                  orElse: () => const SizedBox.shrink(),
                  data: (items) => items.isEmpty
                      ? const SizedBox.shrink()
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.l10n.recentRecords,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            for (final record in items.take(5))
                              _RecordCard(record: record),
                          ],
                        ),
                ),
                if (guide.note != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    guide.note!,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: context.onSurfaceMuted),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({required this.record});

  final ThoughtRecord record;

  @override
  Widget build(BuildContext context) {
    final when = DateFormat('MMM d · h:mm a').format(record.at);
    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            when,
            style: Theme.of(context)
                .textTheme
                .labelSmall
                ?.copyWith(color: context.onSurfaceMuted),
          ),
          if (record.situation.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(record.situation, style: Theme.of(context).textTheme.bodySmall),
          ],
          const SizedBox(height: 6),
          Text(
            context.l10n.thoughtPrefix(record.thought),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (record.evidence.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              context.l10n.evidencePrefix(record.evidence),
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: context.onSurfaceMuted),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            context.l10n.balancedPrefix(record.balanced),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}