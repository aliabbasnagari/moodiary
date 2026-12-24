import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:moodiary/data/billing_backend.dart';
import 'package:moodiary/data/feature_flags.dart';
import 'package:moodiary/data/repositories_provider.dart';
import 'package:moodiary/main.dart';
import 'package:moodiary/models/mood.dart';
import 'package:moodiary/models/mood_entry_serializers.dart';
import 'package:moodiary/state/feature_flags_provider.dart';

class _PremiumBackend implements BillingBackend {
  @override
  bool get purchasesAvailable => true;

  @override
  Stream<Entitlements> entitlements() => Stream.value(Entitlements.premium);

  @override
  Future<PurchaseOutcome> purchase(PremiumPlan plan) async =>
      PurchaseOutcome.unavailable;

  @override
  Future<void> restorePurchases() async {}
}

/// Five logs clustered around 9:15 PM on distinct recent days — enough
/// evidence for the learned suggestion to differ from the 8:00 PM
/// default (same fixture as the smart-reminder tests).
DateTime _at(int daysAgo, int hour, int minute) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day - daysAgo, hour, minute);
}

void _seedLearnableEntries() {
  SharedPreferences.setMockInitialValues({
    'mood_entries_v1': MoodEntrySerializers.encode([
      MoodEntry(mood: Mood.happy, loggedAt: _at(1, 21, 10)),
      MoodEntry(mood: Mood.happy, loggedAt: _at(2, 21, 15)),
      MoodEntry(mood: Mood.happy, loggedAt: _at(3, 21, 5)),
      MoodEntry(mood: Mood.happy, loggedAt: _at(5, 21, 20)),
      MoodEntry(mood: Mood.happy, loggedAt: _at(8, 21, 10)),
    ]),
  });
}

Future<void> _openReminderSheet(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Daily reminder'));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('parseFlagDefines', () {
    test('parses true/false pairs, ignores junk', () {
      final parsed = parseFlagDefines(
          'premiumGatesEnabled=true,aiSummaries=0,nonsense=1,=true,weird');
      expect(parsed, {
        AppFlag.premiumGatesEnabled: true,
        AppFlag.aiSummaries: false,
      });
    });

    test('empty payload parses to nothing', () {
      expect(parseFlagDefines(''), isEmpty);
    });
  });

  group('assignVariant', () {
    test('stable for the same install and experiment', () {
      final a = assignVariant('install-1', 'paywallVariant');
      final b = assignVariant('install-1', 'paywallVariant');
      expect(a, b);
      expect(kRegisteredExperiments['paywallVariant'], contains(a));
    });

    test('unregistered experiments assign nothing', () {
      expect(assignVariant('install-1', 'nope'), isNull);
    });

    test('splits installs across variants', () {
      final counts = <String, int>{};
      for (var i = 0; i < 200; i++) {
        final variant = assignVariant('install-$i', 'paywallVariant')!;
        counts[variant] = (counts[variant] ?? 0) + 1;
      }
      expect(counts.keys, hasLength(2));
      for (final count in counts.values) {
        expect(count, greaterThan(20),
            reason: 'assignment looks degenerate: $counts');
      }
    });
  });

  group('FeatureFlags layering', () {
    test('qa overrides beat defines beat defaults', () {
      const flags = FeatureFlags(
        defineOverrides: {AppFlag.aiSummaries: true},
        qaOverrides: {AppFlag.aiSummaries: false},
      );
      expect(flags.isEnabled(AppFlag.aiSummaries), isFalse);
      expect(flags.isEnabled(AppFlag.premiumGatesEnabled), isFalse);

      const defineOnly = FeatureFlags(
          defineOverrides: {AppFlag.aiSummaries: true});
      expect(defineOnly.isEnabled(AppFlag.aiSummaries), isTrue);
      expect(const FeatureFlags().isEnabled(AppFlag.aiSummaries), isFalse);
    });

    test('withQaOverride clears with null', () {
      final flags =
          const FeatureFlags().withQaOverride(AppFlag.aiSummaries, true);
      expect(flags.isEnabled(AppFlag.aiSummaries), isTrue);
      expect(
        flags
            .withQaOverride(AppFlag.aiSummaries, null)
            .isEnabled(AppFlag.aiSummaries),
        isFalse,
      );
    });
  });

  group('FeatureFlagsNotifier', () {
    test('hydrates qa overrides, install id, and assignments', () async {
      SharedPreferences.setMockInitialValues({
        'feature_flag_overrides_v1':
            '{"premiumGatesEnabled":true,"notAFlag":true}',
      });
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(featureFlagsProvider.notifier);
      await notifier.whenLoaded;

      final flags = container.read(featureFlagsProvider);
      expect(flags.isEnabled(AppFlag.premiumGatesEnabled), isTrue);

      final prefs = await SharedPreferences.getInstance();
      final installId = prefs.getString('install_id_v1');
      expect(installId, isNotNull);
      expect(flags.variantOf('paywallVariant'),
          assignVariant(installId!, 'paywallVariant'));
    });

    test('keeps the same assignment across reloads', () async {
      SharedPreferences.setMockInitialValues({});
      final first = ProviderContainer();
      final firstNotifier = first.read(featureFlagsProvider.notifier);
      await firstNotifier.whenLoaded;
      final installId =
          (await SharedPreferences.getInstance()).getString('install_id_v1');
      final firstVariant =
          first.read(featureFlagsProvider).variantOf('paywallVariant');
      first.dispose();

      // A fresh container simulates the next app launch with the
      // persisted install id.
      SharedPreferences.setMockInitialValues({
        'install_id_v1': installId!,
      });
      final second = ProviderContainer();
      addTearDown(second.dispose);
      final secondNotifier = second.read(featureFlagsProvider.notifier);
      await secondNotifier.whenLoaded;
      expect(second.read(featureFlagsProvider).variantOf('paywallVariant'),
          firstVariant);
    });

    test('setQaOverride persists and clears', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(featureFlagsProvider.notifier);
      await notifier.whenLoaded;

      await notifier.setQaOverride(AppFlag.aiSummaries, true);
      expect(
          container.read(featureFlagsProvider).isEnabled(AppFlag.aiSummaries),
          isTrue);
      var prefs = await SharedPreferences.getInstance();
      expect(
        jsonDecode(prefs.getString('feature_flag_overrides_v1')!),
        {'aiSummaries': true},
      );

      await notifier.setQaOverride(AppFlag.aiSummaries, null);
      expect(
          container.read(featureFlagsProvider).isEnabled(AppFlag.aiSummaries),
          isFalse);
      prefs = await SharedPreferences.getInstance();
      expect(
        jsonDecode(prefs.getString('feature_flag_overrides_v1')!),
        isEmpty,
      );
    });
  });

  group('smart-reminder suggestion respects premium gating', () {
    testWidgets('hidden for free users once gating is enabled',
        (tester) async {
      _seedLearnableEntries();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          'feature_flag_overrides_v1', '{"premiumGatesEnabled":true}');

      await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
      await tester.pumpAndSettle();
      await _openReminderSheet(tester);
      await tester.pumpAndSettle();

      expect(find.textContaining('You usually log around'), findsNothing);
    });

    testWidgets('visible for premium users once gating is enabled',
        (tester) async {
      _seedLearnableEntries();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          'feature_flag_overrides_v1', '{"premiumGatesEnabled":true}');

      await tester.pumpWidget(ProviderScope(
        overrides: [
          billingBackendProvider.overrideWith((ref) => _PremiumBackend()),
        ],
        child: const MoodiaryApp(),
      ));
      await tester.pumpAndSettle();
      await _openReminderSheet(tester);
      await tester.pumpAndSettle();

      expect(find.textContaining('You usually log around'), findsOneWidget);
    });
  });
}