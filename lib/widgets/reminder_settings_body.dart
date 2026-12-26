import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/feature_flags.dart';
import '../l10n/context.dart';
import '../services/reminder_service.dart';
import '../state/entitlements_provider.dart';
import '../state/feature_flags_provider.dart';
import '../state/reminder_provider.dart';
import 'app_card.dart';

/// The reminder controls — enable toggle, time, and test notification —
/// shared by the [ReminderSheet] bottom sheet and the Settings screen.
///
/// Feedback appears inline below the controls — no snackbars, which would
/// render behind sheets and dialogs.
class ReminderSettingsBody extends ConsumerStatefulWidget {
  const ReminderSettingsBody({super.key});

  @override
  ConsumerState<ReminderSettingsBody> createState() =>
      _ReminderSettingsBodyState();
}

class _ReminderSettingsBodyState extends ConsumerState<ReminderSettingsBody> {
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
        _setStatus(context.l10n.nudgeOn(time.format(context)));
      case ReminderOutcome.disabled:
        _setStatus(context.l10n.nudgeOff);
      case ReminderOutcome.permissionDenied:
        _setStatus(
          context.l10n.notificationsBlocked,
          isError: true,
        );
      case ReminderOutcome.unsupported:
        _setStatus(context.l10n.deviceUnsupported, isError: true);
      case ReminderOutcome.failed:
        _setStatus(context.l10n.updateFailed, isError: true);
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
    _setStatus(context.l10n.reminderTimeSetTo(time.format(context)));
  }

  Future<void> _sendTest() async {
    final ok = await ReminderService.showTest();
    if (!mounted) return;
    _setStatus(
      ok ? context.l10n.testSent : context.l10n.testFailed,
      isError: !ok,
    );
  }

  /// Applies the learned typical time — the manual picker stays available,
  /// so this is a suggestion, never an override (PHASES.md Phase 5).
  Future<void> _applySuggestion(TimeOfDay time) async {
    await ref.read(reminderProvider.notifier).setTime(time);
    if (!mounted) return;
    _setStatus(context.l10n.reminderTimeSetTo(time.format(context)));
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(reminderProvider);
    final suggestion = ref.watch(typicalLogTimeProvider);
    final timeLabel = settings.time.format(context);
    final status = _status;

    // Only worth offering when it would actually move the reminder.
    final suggestionDiffers = suggestion != null &&
        _minutesApart(settings.time, suggestion) > 30;

    // Smart reminders are a premium perk (PHASES.md Phase 3/5). The
    // premiumGatesEnabled flag stays off until the paywall exists, so
    // everyone sees the suggestion today; once gating activates, it
    // hides from non-premium users instead of showing a lock nobody
    // can open.
    final suggestionAllowed = !ref
            .watch(featureFlagsProvider)
            .isEnabled(AppFlag.premiumGatesEnabled) ||
        ref.watch(isPremiumProvider);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!ReminderService.supported) ...[
          const SizedBox(height: 12),
          Text(
            context.l10n.remindersUnsupported,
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
            context.l10n.checkInNudge,
            style: TextStyle(color: context.onSurface),
          ),
          subtitle: Text(
            settings.enabled
                ? context.l10n.everyDayAt(timeLabel)
                : context.l10n.off,
            style: TextStyle(color: context.onSurfaceMuted),
          ),
          onChanged: settings.busy ? null : _toggle,
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.schedule, color: context.onSurfaceMuted),
          title: Text(
            context.l10n.reminderTime,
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
        if (suggestionAllowed && suggestion != null && suggestionDiffers) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(
                Icons.auto_awesome,
                size: 16,
                color: context.onSurfaceMuted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.l10n.youUsuallyLogAround(suggestion.format(context)),
                  style: TextStyle(
                    fontSize: 13,
                    color: context.onSurfaceMuted,
                  ),
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: settings.busy
                  ? null
                  : () => _applySuggestion(suggestion),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
              child: Text(context.l10n.useThisTime),
            ),
          ),
        ],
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
            label: Text(context.l10n.sendTestNotification),
          ),
        ),
      ],
    );
  }
}

/// Shortest distance between two times on a 24h clock, in minutes
/// (11:50 PM and 12:10 AM are 20 apart, not 1420).
int _minutesApart(TimeOfDay a, TimeOfDay b) {
  final diff = (a.hour * 60 + a.minute - (b.hour * 60 + b.minute)).abs();
  return diff > 720 ? 1440 - diff : diff;
}