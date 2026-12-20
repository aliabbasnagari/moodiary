import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:moodiary/main.dart';
import 'package:moodiary/models/goal.dart';
import 'package:moodiary/state/goals_provider.dart';
import 'package:moodiary/state/onboarding_provider.dart';
import 'package:moodiary/state/reminder_provider.dart';
import 'package:moodiary/state/theme_mode_provider.dart';

const _timezoneChannel = MethodChannel('flutter_timezone');
const _notificationsChannel =
    MethodChannel('dexterous.com/flutter/local_notifications');

void _mockReminderChannels() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_timezoneChannel, (call) async => 'Etc/UTC');
  messenger.setMockMethodCallHandler(_notificationsChannel,
      (MethodCall call) async {
    switch (call.method) {
      case 'requestNotificationsPermission':
        return true;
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

/// Pumps the app with onboarding forced on and returns its container.
Future<ProviderContainer> _pumpOnboarding(WidgetTester tester) async {
  ProviderContainer? container;
  await tester.pumpWidget(ProviderScope(
    overrides: [
      onboardingCompletedProvider.overrideWith((ref) => false),
    ],
    child: Builder(builder: (context) {
      container = ProviderScope.containerOf(context);
      return const MoodiaryApp();
    }),
  ));
  await tester.pumpAndSettle();
  return container!;
}

Future<void> _reachPersonalization(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
  }
  expect(find.text('Make it yours'), findsOneWidget);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // No native plugin registers itself in tests, so the local-notifications
  // plugin would throw inside ReminderService._ensureReady without this.
  AndroidFlutterLocalNotificationsPlugin.registerWith();

  testWidgets('theme picks apply and persist, including system',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = await _pumpOnboarding(tester);
    await _reachPersonalization(tester);

    await tester.ensureVisible(find.text('Dark'));
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(container.read(themeModeProvider), ThemeMode.dark);
    var prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('theme_mode'), 'dark');

    await tester.ensureVisible(find.text('System'));
    await tester.tap(find.text('System'));
    await tester.pumpAndSettle();
    expect(container.read(themeModeProvider), ThemeMode.system);
    prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('theme_mode'), 'system');
  });

  testWidgets('goal focus chips persist', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = await _pumpOnboarding(tester);
    await _reachPersonalization(tester);

    await tester.tap(find.text('A few times a week'));
    await tester.pumpAndSettle();

    expect(container.read(goalsProvider).type, GoalType.weekly);
    final prefs = await SharedPreferences.getInstance();
    expect(Goal.decode(prefs.getString('mood_goal_v1')).type, GoalType.weekly);
  });

  testWidgets('reminder opt-in enables the nudge on completion',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    _mockReminderChannels();
    addTearDown(_clearReminderChannelMocks);
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final container = await _pumpOnboarding(tester);
    await _reachPersonalization(tester);

    final tile = find.ancestor(
      of: find.text('Daily reminder at 8:00 PM'),
      matching: find.byType(SwitchListTile),
    );
    await tester.tap(tile);
    await tester.pumpAndSettle();
    // The opt-in is only a choice until "Start my diary" applies it.
    expect(container.read(reminderProvider).enabled, isFalse);

    await tester.tap(find.text('Start my diary'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));

    expect(container.read(reminderProvider).enabled, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('reminder_enabled'), isTrue);
    expect(prefs.getInt('reminder_hour'), 20);
    expect(prefs.getInt('reminder_minute'), 0);
  });

  testWidgets('skip changes nothing', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = await _pumpOnboarding(tester);

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(find.text('How are you feeling?'), findsOneWidget);
    expect(container.read(goalsProvider).type, GoalType.daily);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('reminder_enabled'), isNot(true));
    expect(prefs.getString('theme_mode'), isNull);
  });
}