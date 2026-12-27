import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' as intl;

import '../l10n/app_localizations.dart';
import '../l10n/context.dart';
import '../models/mood.dart';
import '../models/trigger.dart';
import '../state/mood_entries_provider.dart';
import 'app_card.dart';

/// Dialog for editing an existing mood entry.
///
/// Lets the user change the mood, note, and triggers. The original
/// prompt response is preserved and shown read-only.
class MoodEntryEditDialog extends ConsumerStatefulWidget {
  final MoodEntry entry;

  const MoodEntryEditDialog({super.key, required this.entry});

  @override
  ConsumerState<MoodEntryEditDialog> createState() =>
      _MoodEntryEditDialogState();
}

class _MoodEntryEditDialogState extends ConsumerState<MoodEntryEditDialog> {
  late Mood _selectedMood;
  late Set<Trigger> _selectedTriggers;
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _selectedMood = widget.entry.mood;
    _selectedTriggers = widget.entry.triggers.toSet();
    _noteController = TextEditingController(text: widget.entry.note ?? '');
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.l10n.editEntryTitle(
          DateFormatHelper.format(context.l10n, widget.entry.loggedAt))),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Mood selector
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final mood in Mood.values)
                  ChoiceChip(
                    label: Text(mood.label),
                    selected: _selectedMood == mood,
                    backgroundColor:
                        mood.color.withValues(alpha: _selectedMood == mood ? 0.25 : 0.08),
                    selectedColor: mood.color.withValues(alpha: 0.4),
                    onSelected: (_) => setState(() => _selectedMood = mood),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            // Prompt response (read-only, if present)
            if (widget.entry.promptResponse != null &&
                widget.entry.promptResponse!.isNotEmpty) ...[
              Text(
                context.l10n.promptResponse,
                style: Theme.of(context).textTheme.labelSmall,
              ),
              const SizedBox(height: 4),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: context.faintTint,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(widget.entry.promptResponse!),
              ),
              const SizedBox(height: 16),
            ],
            // Triggers
            Text(
                context.l10n.triggers,
                style: Theme.of(context).textTheme.labelSmall,
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final trigger in Trigger.values)
                    ActionChip(
                      avatar: Icon(
                        trigger.icon,
                        size: 14,
                        color: _selectedTriggers.contains(trigger)
                            ? Colors.white
                            : trigger.color,
                      ),
                      label: Text(trigger.label),
                      backgroundColor: _selectedTriggers.contains(trigger)
                          ? trigger.color
                          : trigger.color.withValues(alpha: 0.1),
                       labelStyle: TextStyle(
                         color: _selectedTriggers.contains(trigger)
                             ? Colors.white
                             : context.onSurface,
                         fontSize: 12,
                       ),
                       side: BorderSide(color: trigger.color, width: 1),
                       onPressed: () {
                         HapticFeedback.selectionClick();
                         setState(() {
                           if (_selectedTriggers.contains(trigger)) {
                             _selectedTriggers.remove(trigger);
                           } else {
                            _selectedTriggers.add(trigger);
                          }
                        });
                      },
                    ),
                ],
              ),
              const SizedBox(height: 16),
            // Note
            TextField(
              controller: _noteController,
              decoration: InputDecoration(
                labelText: context.l10n.note,
                border: const OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
          ],
        ),
      ),
       actions: [
         TextButton(
           style: TextButton.styleFrom(foregroundColor: Colors.red),
            onPressed: () {
              HapticFeedback.mediumImpact();
              final removed = widget.entry;
              final notifier = ref.read(moodEntriesProvider.notifier);
              final messenger = ScaffoldMessenger.of(context);
              notifier.removeEntry(removed.id);
              Navigator.pop(context);
              messenger
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(
                  content: Text(context.l10n.entryDeleted),
                  duration: const Duration(seconds: 5),
                  action: SnackBarAction(
                    label: context.l10n.undo,
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      notifier.addEntry(removed);
                    },
                  ),
                ));
            },
            child: Text(context.l10n.delete),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.cancel),
          ),
         FilledButton(
           onPressed: () {
             HapticFeedback.mediumImpact();
             final updated = widget.entry.copyWith(
               mood: _selectedMood,
               note: _noteController.text.isEmpty ? null : _noteController.text,
               triggers: _selectedTriggers.toList(),
             );
             ref.read(moodEntriesProvider.notifier).updateEntry(updated);
             Navigator.pop(context);
           },
            child: Text(context.l10n.save),
          ),
      ],
    );
  }
}

/// Simple date formatter used by the dialog title.
class DateFormatHelper {
  static String format(AppLocalizations l10n, DateTime date) {
    final now = DateTime.now();
    final day =
        '${date.year}-${date.month}-${date.day}';
    final today = '${now.year}-${now.month}-${now.day}';
    if (day == today) return l10n.today;
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    if (date.year == yesterday.year &&
        date.month == yesterday.month &&
        date.day == yesterday.day) {
      return l10n.yesterday;
    }
    return '${intl.DateFormat.MMM(l10n.localeName).format(date)} ${date.day}';
  }
}
