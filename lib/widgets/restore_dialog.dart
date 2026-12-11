import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/mood_backup.dart';
import '../state/mood_entries_provider.dart';

/// Opens a dialog that restores entries from a pasted Moodiary backup.
///
/// The restore replaces the current entries; the confirmation snackbar
/// offers Undo. Shared by the Settings screen.
Future<void> showRestoreDialog(BuildContext context, WidgetRef ref) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => const _RestoreDialog(),
  );
}

class _RestoreDialog extends ConsumerStatefulWidget {
  const _RestoreDialog();

  @override
  ConsumerState<_RestoreDialog> createState() => _RestoreDialogState();
}

class _RestoreDialogState extends ConsumerState<_RestoreDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _restore() {
    final backup = MoodBackup.tryDecode(_controller.text);
    if (backup == null) {
      setState(() => _error = 'That doesn\'t look like a Moodiary backup.');
      return;
    }

    // Capture the notifier and messenger: the dialog is disposed when it
    // pops, so the snackbar's Undo must not rely on this widget's ref.
    final notifier = ref.read(moodEntriesProvider.notifier);
    final previous = notifier.restoreAll(backup.entries);
    final count = backup.entries.length;
    final messenger = ScaffoldMessenger.of(context);

    Navigator.pop(context);
    HapticFeedback.mediumImpact();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('Restored $count entr${count == 1 ? 'y' : 'ies'}.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => notifier.restoreAll(previous),
        ),
      ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Restore from backup'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Paste a Moodiary backup JSON below. This replaces your current '
            'entries — you can undo right after.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            minLines: 2,
            maxLines: 5,
            onChanged: (_) => setState(() => _error = null),
            decoration: const InputDecoration(
              hintText: 'Paste backup JSON',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed:
              _controller.text.trim().isEmpty ? null : _restore,
          child: const Text('Restore'),
        ),
      ],
    );
  }
}