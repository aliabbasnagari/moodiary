import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Outcome of a reminder change, so the UI can explain what happened.
enum ReminderOutcome {
  enabled,
  disabled,
  permissionDenied,
  unsupported,
  failed,
}

/// Next local datetime at [hour]:[minute] strictly after [now].
///
/// Pure date math with no plugin calls, so it is unit-testable anywhere.
DateTime nextDailyOccurrence({
  required int hour,
  required int minute,
  required DateTime now,
}) {
  var next = DateTime(now.year, now.month, now.day, hour, minute);
  if (!next.isAfter(now)) {
    next = next.add(const Duration(days: 1));
  }
  return next;
}

/// Thin, crash-proof wrapper around local notifications.
///
/// Every public method is a no-op (or returns a benign value) on unsupported
/// platforms and whenever the plugin throws, so the app never breaks because
/// notifications are unavailable.
abstract final class ReminderService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static const int _reminderId = 7;
  static const int _testId = 8;
  static const String _channelId = 'daily_checkin';
  static const String _channelName = 'Daily check-in';
  static const String _channelDescription =
      'A gentle nudge to log how you feel.';

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    _channelId,
    _channelName,
    description: _channelDescription,
    importance: Importance.high,
  );

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  /// True when this platform can show local notifications at all.
  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Loads time-zone data, initializes the plugin and (on Android) the
  /// notification channel. Safe to call repeatedly; false on any failure.
  static Future<bool> _ensureReady() async {
    if (!supported) return false;
    if (_initialized) return true;
    try {
      tzdata.initializeTimeZones();
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        ),
      );
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        await android?.createNotificationChannel(_channel);
      }
      _initialized = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Asks the OS for notification permission (Android 13+ runtime prompt,
  /// iOS alert/sound). True only when the OS reports it is allowed.
  static Future<bool> ensurePermission() async {
    if (!await _ensureReady()) return false;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        return await android?.requestNotificationsPermission() ?? false;
      }
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      return await ios?.requestPermissions(alert: true, sound: true) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// (Re)schedules the daily reminder at [hour]:[minute] local time,
  /// repeating every day at the same wall-clock time.
  static Future<bool> scheduleDaily(int hour, int minute) async {
    if (!await _ensureReady()) return false;
    try {
      final now = tz.TZDateTime.now(tz.local);
      final next = tz.TZDateTime.from(
        nextDailyOccurrence(hour: hour, minute: minute, now: now),
        tz.local,
      );
      await _plugin.cancel(id: _reminderId);
      await _plugin.zonedSchedule(
        id: _reminderId,
        scheduledDate: next,
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        title: 'How are you feeling?',
        body: 'Take a moment to log today\u2019s mood in Moodiary.',
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Cancels the scheduled daily reminder. Best-effort.
  static Future<void> cancel() async {
    if (!supported) return;
    try {
      await _plugin.cancel(id: _reminderId);
    } catch (_) {
      // Nothing sensible to do if cancelling fails.
    }
  }

  /// Fires an immediate notification so the user can see what they will get.
  static Future<bool> showTest() async {
    if (!await _ensureReady()) return false;
    try {
      await _plugin.show(
        id: _testId,
        title: 'Reminders work',
        body: 'This is what your daily check-in nudge will look like.',
        notificationDetails: _details,
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}