import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../l10n/context.dart';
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
  final l10n = context.l10n;
  final entries = ref.read(moodEntriesProvider);
  if (entries.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.logMoodFirst)),
    );
    return;
  }

  showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: Text(l10n.exportYourDiary),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ExportTile(
              icon: Icons.description_outlined,
              label: l10n.shareAsText,
              subtitle: l10n.shareAsTextSubtitle,
              onTap: () async {
                final messenger = ScaffoldMessenger.of(dialogContext);
                Navigator.pop(dialogContext);
                HapticFeedback.mediumImpact();
                final outcome = await ShareService.share(
                  MoodExporter.diary(entries),
                  title: l10n.shareTitleDiary,
                );
                _reportExport(l10n, messenger, outcome);
              },
            ),
            const SizedBox(height: 8),
            _ExportTile(
              icon: Icons.table_view_outlined,
              label: l10n.shareAsCsv,
              subtitle: l10n.shareAsCsvSubtitle,
              onTap: () async {
                final messenger = ScaffoldMessenger.of(dialogContext);
                Navigator.pop(dialogContext);
                HapticFeedback.mediumImpact();
                final outcome = await ShareService.share(
                  MoodExporter.csv(entries),
                  title: l10n.shareTitleCsv,
                );
                _reportExport(l10n, messenger, outcome);
              },
            ),
            const SizedBox(height: 8),
            _ExportTile(
              icon: Icons.backup_outlined,
              label: l10n.backupAsJson,
              subtitle: l10n.backupAsJsonSubtitle,
              onTap: () async {
                final messenger = ScaffoldMessenger.of(dialogContext);
                Navigator.pop(dialogContext);
                HapticFeedback.mediumImpact();
                final outcome = await ShareService.share(
                  MoodBackup.encode(entries),
                  title: l10n.shareTitleBackup,
                );
                _reportExport(l10n, messenger, outcome);
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.close),
          ),
        ],
      );
    },
  );
}

void _reportExport(AppLocalizations l10n,
    ScaffoldMessengerState messenger, ShareOutcome outcome) {
  switch (outcome) {
    case ShareOutcome.shared:
      // The system share sheet took over; no extra feedback needed.
      break;
    case ShareOutcome.copied:
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
            SnackBar(content: Text(l10n.copiedToClipboard)));
      break;
    case ShareOutcome.failed:
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text(l10n.shareFailed)));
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