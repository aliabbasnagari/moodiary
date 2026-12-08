import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/reminder_service.dart';
import '../state/reminder_provider.dart';
import 'app_card.dart';

/// Bottom sheet for configuring the daily check-in reminder.
///
/// Shows a toggle, the reminder time (tappable to change), and a button that
/// fires a test notification. Feedback appears inline below the controls —
/// no snackbars, which would render behind the sheet route.
class ReminderSheet extends ConsumerStatefulWidget {
  const ReminderSheet({super.key});

  @override
  ConsumerState<ReminderSheet> createState() => _ReminderSheetState();
}

class _ReminderSheetState extends ConsumerState<ReminderSheet> {
  String? _status;
  bool _statusIsError = false;

  void _setStatus(String message, {bool isError = false}) {
    setState(() {
      _status = message;
      _statusIsError = isError;
    });
  }

  Future<void> _toggle(bool enabled) async {
    final outcome =
        await ref.read(reminderProvider.notifier).setEnabled(enabled);
    if (!mounted) return;
    final time = ref.read(reminderProvider).time;
    switch (outcome) {
      case ReminderOutcome.enabled:
        _setStatus('Daily nudge on — see you at ${time.format(context)}.');
      case ReminderOutcome.disabled:
        _setStatus('Daily nudge off.');
      case ReminderOutcome.permissionDenied:
        _setStatus(
          'Notifications are blocked. Allow them in system settings.',
          isError: true,
        );
      case ReminderOutcome.unsupported:
        _setStatus('This device can\u2019t show notifications.',
            isError: true);
      case ReminderOutcome.failed:
        _setStatus('Couldn\u2019t update the reminder. Try again.',
            isError: true);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: ref.read(reminderProvider).time,
    );
    if (picked == null || !mounted) return;
    await ref.read(reminderProvider.notifier).setTime(picked);
    if (!mounted) return;
    final time = ref.read(reminderProvider).time;
    _setStatus('Reminder time set to ${time.format(context)}.');
  }

  Future<void> _sendTest() async {
    final ok = await ReminderService.showTest();
    if (!mounted) return;
    _setStatus(
      ok
          ? 'Test notification sent — check your notification shade.'
          : 'Couldn\u2019t send a test notification on this device.',
      isError: !ok,
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(reminderProvider);
    final timeLabel = settings.time.format(context);
    final status = _status;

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
                'Daily reminder',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: context.onSurface,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                'A gentle nudge to log how you feel — even on busy days.',
                style: TextStyle(color: context.onSurfaceMuted),
              ),
              if (!ReminderService.supported) ...[
                const SizedBox(height: 12),
                Text(
                  'Reminders aren\u2019t supported on this device.',
                  style: TextStyle(
                    color: context.onSurfaceFaint,
                    fontSize: 13,
                  ),
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: settings.enabled,
                title: Text(
                  'Check-in nudge',
                  style: TextStyle(color: context.onSurface),
                ),
                subtitle: Text(
                  settings.enabled ? 'Every day at $timeLabel' : 'Off',
                  style: TextStyle(color: context.onSurfaceMuted),
                ),
                onChanged: settings.busy ? null : _toggle,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.schedule, color: context.onSurfaceMuted),
                title: Text(
                  'Reminder time',
                  style: TextStyle(color: context.onSurface),
                ),
                subtitle: Text(
                  timeLabel,
                  style: TextStyle(color: context.onSurfaceMuted),
                ),
                trailing: Icon(
                  Icons.edit,
                  size: 20,
                  color: context.onSurfaceFaint,
                ),
                onTap: settings.busy ? null : _pickTime,
              ),
              if (status != null) ...[
                const SizedBox(height: 4),
                Text(
                  status,
                  style: TextStyle(
                    fontSize: 13,
                    color: _statusIsError
                        ? Theme.of(context).colorScheme.error
                        : context.onSurfaceMuted,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: settings.busy ? null : _sendTest,
                  icon: const Icon(Icons.add_alert, size: 20),
                  label: const Text('Send test notification'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}