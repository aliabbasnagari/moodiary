import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:moodiary/main.dart';
import 'package:moodiary/screens/crisis_support_screen.dart';
import 'package:moodiary/screens/legal_screens.dart';
import 'package:moodiary/state/onboarding_provider.dart';

const _launcherChannel = MethodChannel('plugins.flutter.io/url_launcher');

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('home footer opens crisis resources and launches actions',
      (WidgetTester tester) async {
    final opened = <String>[];
    final binaryMessenger = TestDefaultBinaryMessengerBinding.instance
        .defaultBinaryMessenger;
    binaryMessenger.setMockMethodCallHandler(_launcherChannel,
        (MethodCall call) async {
      final args = call.arguments;
      if (args is Map && args['url'] != null) {
        opened.add(args['url'] as String);
      }
      return true;
    });
    addTearDown(
        () => binaryMessenger.setMockMethodCallHandler(_launcherChannel, null));

    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Need help now?'));
    await tester.pumpAndSettle();

    expect(find.byType(CrisisSupportScreen), findsOneWidget);
    expect(find.text('In an emergency'), findsOneWidget);
    expect(find.text('988 Suicide & Crisis Lifeline (US)'), findsOneWidget);
    expect(find.text('Crisis Text Line'), findsOneWidget);

    // The resource list is a lazy ListView: scroll to reveal the lower
    // cards before asserting on them.
    final crisisList = find.descendant(
        of: find.byType(CrisisSupportScreen), matching: find.byType(Scrollable));

    await tester.ensureVisible(find.text('Call 988'));
    await tester.pump();
    await tester.tap(find.text('Call 988'));
    await tester.pumpAndSettle();
    expect(opened, ['tel:988']);

    await tester.scrollUntilVisible(
        find.text('Samaritans (UK & ROI)'), 250,
        scrollable: crisisList);
    expect(find.text('Samaritans (UK & ROI)'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Findahelpline'), 250,
        scrollable: crisisList);
    expect(find.text('Findahelpline'), findsOneWidget);

    await tester.tap(find.text('Open findahelpline.com'));
    await tester.pumpAndSettle();
    expect(opened, ['tel:988', 'https://findahelpline.com']);

    await tester.scrollUntilVisible(
        find.textContaining('self-care tracking tool'), 250,
        scrollable: crisisList);
    expect(find.textContaining('not a medical device'), findsOneWidget);
  });

  testWidgets('crisis screen reports when an action cannot open',
      (WidgetTester tester) async {
    final binaryMessenger = TestDefaultBinaryMessengerBinding.instance
        .defaultBinaryMessenger;
    binaryMessenger.setMockMethodCallHandler(
        _launcherChannel, (MethodCall call) async => false);
    addTearDown(
        () => binaryMessenger.setMockMethodCallHandler(_launcherChannel, null));

    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Need help now?'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Text HOME to 741741'));
    await tester.pump();
    await tester.tap(find.text('Text HOME to 741741'));
    await tester.pumpAndSettle();

    expect(
        find.text(
            'Couldn\'t open Text HOME to 741741 on this device.'),
        findsOneWidget);
  });

  testWidgets('settings links to crisis resources and legal screens',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Support & legal'), findsOneWidget);

    await tester.tap(find.text('Crisis & support resources'));
    await tester.pumpAndSettle();
    expect(find.byType(CrisisSupportScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Privacy policy'));
    await tester.pumpAndSettle();
    expect(find.byType(PrivacyPolicyScreen), findsOneWidget);
    expect(find.textContaining('local-first'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Terms of service'));
    await tester.pumpAndSettle();
    expect(find.byType(TermsOfServiceScreen), findsOneWidget);
    expect(find.textContaining('not a medical device'), findsWidgets);
  });

  testWidgets('onboarding shows the disclaimer and legal links',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          onboardingCompletedProvider.overrideWith((ref) => false),
        ],
        child: const MoodiaryApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('not medical advice'), findsOneWidget);
    await tester.tap(find.text('Privacy policy'));
    await tester.pumpAndSettle();
    expect(find.byType(PrivacyPolicyScreen), findsOneWidget);
  });
}