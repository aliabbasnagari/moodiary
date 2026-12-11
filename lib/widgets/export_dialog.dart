import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/mood_backup.dart';
import '../models/mood_exporter.dart';
import '../services/share_service.dart';
import '../state/mood_entries_provider.dart';
import 'app_card.dart';

/// Offers to share the diary as text, CSV, or a restorable JSON backup.
///
/// When there is nothing to export yet, a snackbar explains why instead.
/// Shared by the home app bar and the Settings screen.
void showExportDialog(BuildContext context, WidgetRef ref) {
  final entries = ref.read(moodEntriesProvider);
  if (entries.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Log a mood first — nothing to export yet.')),
    );
    return;
  }

  showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Export your diary'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ExportTile(
              icon: Icons.description_outlined,
              label: 'Share as text',
              subtitle: 'A readable diary you can paste anywhere.',
              onTap: () async {
                final messenger = ScaffoldMessenger.of(dialogContext);
                Navigator.pop(dialogContext);
                HapticFeedback.mediumImpact();
                final outcome = await ShareService.share(
                  MoodExporter.diary(entries),
                  title: 'Moodiary diary',
                );
                _reportExport(messenger, outcome);
              },
            ),
            const SizedBox(height: 8),
            _ExportTile(
              icon: Icons.table_view_outlined,
              label: 'Share as CSV',
              subtitle: 'One row per entry, ready for a spreadsheet.',
              onTap: () async {
                final messenger = ScaffoldMessenger.of(dialogContext);
                Navigator.pop(dialogContext);
                HapticFeedback.mediumImpact();
                final outcome = await ShareService.share(
                  MoodExporter.csv(entries),
                  title: 'Moodiary CSV',
                );
                _reportExport(messenger, outcome);
              },
            ),
            const SizedBox(height: 8),
            _ExportTile(
              icon: Icons.backup_outlined,
              label: 'Backup as JSON',
              subtitle: 'A restorable copy — use Restore in Settings.',
              onTap: () async {
                final messenger = ScaffoldMessenger.of(dialogContext);
                Navigator.pop(dialogContext);
                HapticFeedback.mediumImpact();
                final outcome = await ShareService.share(
                  MoodBackup.encode(entries),
                  title: 'Moodiary backup',
                );
                _reportExport(messenger, outcome);
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      );
    },
  );
}

void _reportExport(
    ScaffoldMessengerState messenger, ShareOutcome outcome) {
  switch (outcome) {
    case ShareOutcome.shared:
      // The system share sheet took over; no extra feedback needed.
      break;
    case ShareOutcome.copied:
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
            const SnackBar(content: Text('Copied to clipboard')));
      break;
    case ShareOutcome.failed:
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('Couldn\'t share on this device.')));
      break;
  }
}

/// A single tappable option inside the export dialog.
class _ExportTile extends StatelessWidget {
  const _ExportTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: context.faintTint,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: context.onSurfaceMuted),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: Theme.of(context)
                          .textTheme
                          .bodyLarge
                          ?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: context.onSurface)),
                  Text(subtitle,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: context.onSurfaceMuted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}