import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/reminder_service.dart';

const String _kEnabledKey = 'reminder_enabled';
const String _kHourKey = 'reminder_hour';
const String _kMinuteKey = 'reminder_minute';

/// Immutable snapshot of the daily-reminder settings.
class ReminderSettings {
  const ReminderSettings({
    required this.enabled,
    required this.time,
    this.busy = false,
  });

  final bool enabled;
  final TimeOfDay time;
  final bool busy;

  ReminderSettings copyWith({bool? enabled, TimeOfDay? time, bool? busy}) =>
      ReminderSettings(
        enabled: enabled ?? this.enabled,
        time: time ?? this.time,
        busy: busy ?? this.busy,
      );
}

/// Owns reminder settings and keeps the OS schedule in sync with them.
///
/// Settings persist to [SharedPreferences]. When the reminder is on, the
/// service is asked to (re)schedule it at startup and after every change.
class ReminderNotifier extends StateNotifier<ReminderSettings> {
  ReminderNotifier()
      : super(const ReminderSettings(
          enabled: false,
          time: TimeOfDay(hour: 20, minute: 0),
        )) {
    _ready = _load();
  }

  late final Future<void> _ready;

  /// Completes once the persisted settings have been loaded (and, if the
  /// reminder was on, re-armed). Useful in tests.
  Future<void> get whenLoaded => _ready;

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final enabled = prefs.getBool(_kEnabledKey) ?? false;
      final time = TimeOfDay(
        hour: prefs.getInt(_kHourKey) ?? 20,
        minute: prefs.getInt(_kMinuteKey) ?? 0,
      );
      state = ReminderSettings(enabled: enabled, time: time);
      if (enabled) {
        // Re-arm on startup; best-effort — permission lives in the OS.
        await ReminderService.scheduleDaily(time.hour, time.minute);
      }
    } catch (_) {
      // Storage unavailable (e.g. tests without mocks): keep defaults.
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kEnabledKey, state.enabled);
      await prefs.setInt(_kHourKey, state.time.hour);
      await prefs.setInt(_kMinuteKey, state.time.minute);
    } catch (_) {
      // Storage unavailable: settings stay in memory for this session.
    }
  }

  /// Turns the daily nudge on or off, requesting OS permission when enabling.
  Future<ReminderOutcome> setEnabled(bool enabled) async {
    if (state.busy) return ReminderOutcome.failed;
    state = state.copyWith(busy: true);
    try {
      if (!enabled) {
        await ReminderService.cancel();
        state = state.copyWith(enabled: false);
        await _persist();
        return ReminderOutcome.disabled;
      }
      if (!ReminderService.supported) {
        return ReminderOutcome.unsupported;
      }
      final granted = await ReminderService.ensurePermission();
      if (!granted) {
        return ReminderOutcome.permissionDenied;
      }
      final scheduled = await ReminderService.scheduleDaily(
        state.time.hour,
        state.time.minute,
      );
      if (!scheduled) {
        return ReminderOutcome.failed;
      }
      state = state.copyWith(enabled: true);
      await _persist();
      return ReminderOutcome.enabled;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  /// Changes the reminder time; reschedules immediately when it is on.
  Future<void> setTime(TimeOfDay time) async {
    state = state.copyWith(time: time);
    await _persist();
    if (state.enabled) {
      await ReminderService.scheduleDaily(time.hour, time.minute);
    }
  }
}

final reminderProvider =
    StateNotifierProvider<ReminderNotifier, ReminderSettings>((ref) {
  return ReminderNotifier();
});