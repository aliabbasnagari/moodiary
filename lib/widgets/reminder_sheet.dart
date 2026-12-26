import 'package:flutter/material.dart';

import '../l10n/context.dart';
import 'app_card.dart';
import 'reminder_settings_body.dart';

/// Bottom sheet for configuring the daily check-in reminder.
///
/// Thin chrome (surface, rounded top, drag handle, title) around the shared
/// [ReminderSettingsBody] that the Settings screen embeds as well.
class ReminderSheet extends StatelessWidget {
  const ReminderSheet({super.key});

  @override
  Widget build(BuildContext context) {
    // A Material (not a decorated Container) so the ListTiles below paint
    // their ink splashes on it — a colored DecoratedBox in between would
    // hide them and trip Flutter's debug assertion.
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag handle, matching the logging sheet.
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.onSurfaceFaint,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                context.l10n.dailyReminder,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: context.onSurface,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                context.l10n.reminderSheetSubtitle,
                style: TextStyle(color: context.onSurfaceMuted),
              ),
              const SizedBox(height: 4),
              const ReminderSettingsBody(),
            ],
          ),
        ),
      ),
    );
  }
}