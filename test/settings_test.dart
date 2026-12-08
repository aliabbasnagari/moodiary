import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:moodiary/main.dart';
import 'package:moodiary/screens/settings_screen.dart';

const _timezoneChannel = MethodChannel('flutter_timezone');
const _notificationsChannel =
    MethodChannel('dexterous.com/flutter/local_notifications');

void _mockReminderChannels() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  // 'Etc/UTC' is a real location in the timezone package; 'UTC' is not and
  // would make tz.getLocation() throw inside ReminderService._ensureReady.
  messenger.setMockMethodCallHandler(_timezoneChannel, (call) async => 'Etc/UTC');
  messenger.setMockMethodCallHandler(_notificationsChannel,
      (MethodCall call) async {
    switch (call.method) {
      case 'requestNotificationsPermission':
        return true;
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

/// Pumps the app with a tall viewport (so every settings row is on screen)
/// and opens Settings from the home app bar.
Future<void> _openSettings(WidgetTester tester) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
  await tester.pumpAndSettle();

  await tester.tap(find.byTooltip('Settings'));
  await tester.pumpAndSettle();

  expect(find.byType(SettingsScreen), findsOneWidget);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // No native plugin registers itself in tests, so the notifications
  // platform instance would be unset and resolvePlatformSpecificImplementation
  // would return null (or throw). registerWith() is the plugin's own hook.
  AndroidFlutterLocalNotificationsPlugin.registerWith();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('opens from the app bar and shows every section',
      (WidgetTester tester) async {
    await _openSettings(tester);

    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Daily reminder'), findsOneWidget);
    expect(find.text('Logging goal'), findsOneWidget);
    expect(find.text('Your data'), findsOneWidget);

    expect(find.text('Dark mode'), findsOneWidget);
    expect(find.text('Check-in nudge'), findsOneWidget);
    expect(find.text('Current goal'), findsOneWidget);
    expect(find.text('Export your diary'), findsOneWidget);
    expect(find.textContaining('stay on this device'), findsOneWidget);
  });

  testWidgets('toggles dark mode from settings and persists it',
      (WidgetTester tester) async {
    await _openSettings(tester);

    final darkSwitch = find.ancestor(
        of: find.text('Dark mode'), matching: find.byType(SwitchListTile));
    expect(tester.widget<SwitchListTile>(darkSwitch).value, isFalse);

    await tester.tap(darkSwitch);
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(darkSwitch).value, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('theme_mode'), 'dark');
  });

  testWidgets('edits the logging goal from the settings row',
      (WidgetTester tester) async {
    await _openSettings(tester);

    expect(find.text('Daily · 1 check-in per day'), findsOneWidget);

    await tester.tap(find.text('Current goal'));
    await tester.pumpAndSettle();

    // The shared goal dialog is up.
    expect(
        find.descendant(
            of: find.byType(AlertDialog), matching: find.text('Logging goal')),
        findsOneWidget);

    // Bump the daily target once, then save.
    await tester.tap(find.byIcon(Icons.add_circle_outline));
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Daily · 2 check-ins per day'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('mood_goal_v1'), contains('"dailyTarget":2'));
  });

  testWidgets('enables the daily nudge from settings and reports success',
      (WidgetTester tester) async {
    // Simulate Android so ReminderService.supported is true and the
    // permission/schedule paths run against the mocked channels.
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    _mockReminderChannels();
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    addTearDown(_clearReminderChannelMocks);

    await _openSettings(tester);

    final nudgeSwitch = find.ancestor(
        of: find.text('Check-in nudge'), matching: find.byType(SwitchListTile));
    await tester.tap(nudgeSwitch);
    await tester.pumpAndSettle();

    expect(find.textContaining('Daily nudge on'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('reminder_enabled'), isTrue);
  });

  testWidgets('offers export from settings and declines politely when empty',
      (WidgetTester tester) async {
    await _openSettings(tester);

    await tester.tap(find.text('Export your diary'));
    await tester.pumpAndSettle();

    expect(find.text('Log a mood first — nothing to export yet.'),
        findsOneWidget);
  });

  testWidgets('goes back to the diary', (WidgetTester tester) async {
    await _openSettings(tester);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.text('How are you feeling?'), findsOneWidget);
    expect(find.byType(SettingsScreen), findsNothing);
  });
}