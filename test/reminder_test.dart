import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:moodiary/main.dart';
import 'package:moodiary/services/reminder_service.dart';
import 'package:moodiary/state/reminder_provider.dart';
import 'package:moodiary/widgets/reminder_sheet.dart';

const _timezoneChannel = MethodChannel('flutter_timezone');
const _notificationsChannel =
    MethodChannel('dexterous.com/flutter/local_notifications');

void _mockReminderChannels({bool permissionGranted = true}) {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  // 'Etc/UTC' is a real location in the timezone package; 'UTC' is not and
  // would make tz.getLocation() throw inside ReminderService._ensureReady.
  messenger.setMockMethodCallHandler(_timezoneChannel, (call) async => 'Etc/UTC');
  messenger.setMockMethodCallHandler(_notificationsChannel,
      (MethodCall call) async {
    switch (call.method) {
      case 'requestNotificationsPermission':
        return permissionGranted;
      // The Android initialize() downcasts the reply to a non-nullable bool,
      // so null would throw a TypeError inside _ensureReady.
      case 'initialize':
        return true;
      default:
        return null;
    }
  });
}

void _clearReminderChannelMocks() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_timezoneChannel, null);
  messenger.setMockMethodCallHandler(_notificationsChannel, null);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // No native plugin registers itself in tests, so FlutterLocalNotifications
  // Platform.instance would be unset and resolvePlatformSpecificImplementation
  // would return null (or throw). registerWith() is the plugin's own hook.
  AndroidFlutterLocalNotificationsPlugin.registerWith();

  group('nextDailyOccurrence', () {
    final now = DateTime(2026, 12, 7, 10, 30);

    test('lands later the same day when the time has not passed', () {
      expect(
        nextDailyOccurrence(hour: 20, minute: 0, now: now),
        DateTime(2026, 12, 7, 20, 0),
      );
    });

    test('rolls to tomorrow when the time has already passed', () {
      expect(
        nextDailyOccurrence(hour: 9, minute: 0, now: now),
        DateTime(2026, 12, 8, 9, 0),
      );
    });

    test('is strictly in the future when the time equals now', () {
      expect(
        nextDailyOccurrence(hour: 10, minute: 30, now: now),
        DateTime(2026, 12, 8, 10, 30),
      );
    });
  });

  group('ReminderNotifier', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      // Simulate Android so ReminderService.supported is true and the
      // permission/schedule paths run against the mocked channels.
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      _mockReminderChannels();
    });

    tearDown(() {
      _clearReminderChannelMocks();
      debugDefaultTargetPlatformOverride = null;
    });

    test('defaults to disabled at 8:00 PM', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(reminderProvider.notifier);
      await notifier.whenLoaded;

      final settings = container.read(reminderProvider);
      expect(settings.enabled, isFalse);
      expect(settings.time, const TimeOfDay(hour: 20, minute: 0));
      expect(settings.busy, isFalse);
    });

    test('loads persisted settings and re-arms an enabled reminder', () async {
      SharedPreferences.setMockInitialValues({
        'reminder_enabled': true,
        'reminder_hour': 21,
        'reminder_minute': 30,
      });
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(reminderProvider.notifier);
      await notifier.whenLoaded;

      final settings = container.read(reminderProvider);
      expect(settings.enabled, isTrue);
      expect(settings.time, const TimeOfDay(hour: 21, minute: 30));
    });

    test('enabling requests permission, schedules, and persists', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(reminderProvider.notifier);
      await notifier.whenLoaded;

      final outcome = await notifier.setEnabled(true);

      expect(outcome, ReminderOutcome.enabled);
      final settings = container.read(reminderProvider);
      expect(settings.enabled, isTrue);
      expect(settings.busy, isFalse);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('reminder_enabled'), isTrue);
      expect(prefs.getInt('reminder_hour'), 20);
      expect(prefs.getInt('reminder_minute'), 0);
    });

    test('enabling without permission reports permissionDenied', () async {
      _mockReminderChannels(permissionGranted: false);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(reminderProvider.notifier);
      await notifier.whenLoaded;

      final outcome = await notifier.setEnabled(true);

      expect(outcome, ReminderOutcome.permissionDenied);
      expect(container.read(reminderProvider).enabled, isFalse);
      expect(container.read(reminderProvider).busy, isFalse);
    });

    test('disabling cancels and persists', () async {
      SharedPreferences.setMockInitialValues({
        'reminder_enabled': true,
        'reminder_hour': 9,
        'reminder_minute': 15,
      });
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(reminderProvider.notifier);
      await notifier.whenLoaded;

      final outcome = await notifier.setEnabled(false);

      expect(outcome, ReminderOutcome.disabled);
      expect(container.read(reminderProvider).enabled, isFalse);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('reminder_enabled'), isFalse);
    });

    test('setTime persists and reschedules while enabled', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(reminderProvider.notifier);
      await notifier.whenLoaded;
      await notifier.setEnabled(true);

      await notifier.setTime(const TimeOfDay(hour: 7, minute: 15));

      expect(container.read(reminderProvider).time,
          const TimeOfDay(hour: 7, minute: 15));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('reminder_hour'), 7);
      expect(prefs.getInt('reminder_minute'), 15);
    });
  });

  testWidgets('bell opens the sheet, toggling the nudge persists, '
      'and the test button reports success', (tester) async {
    SharedPreferences.setMockInitialValues({});
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    _mockReminderChannels();
    addTearDown(_clearReminderChannelMocks);
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Daily reminder'));
    await tester.pumpAndSettle();

    final sheet = find.byType(ReminderSheet);
    expect(
        find.descendant(
            of: sheet, matching: find.text('Check-in nudge')),
        findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('Off')),
        findsOneWidget);

    await tester.tap(
        find.descendant(of: sheet, matching: find.byType(SwitchListTile)));
    await tester.pumpAndSettle();

    expect(find.textContaining('Daily nudge on'), findsOneWidget);
    final tile = tester.widget<SwitchListTile>(find.descendant(
        of: sheet, matching: find.byType(SwitchListTile)));
    expect(tile.value, isTrue);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('reminder_enabled'), isTrue);

    await tester.tap(find.text('Send test notification'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Test notification sent'), findsOneWidget);
  });
}