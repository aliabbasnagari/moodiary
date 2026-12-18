import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:moodiary/data/billing_backend.dart';
import 'package:moodiary/data/repositories_provider.dart';
import 'package:moodiary/state/entitlements_provider.dart';
import 'package:moodiary/widgets/premium_gate.dart';

/// Premium-flavored [BillingBackend] for tests and the QA override path.
class _PremiumBackend implements BillingBackend {
  PurchaseOutcome lastOutcome = PurchaseOutcome.unavailable;
  PremiumPlan? lastPlan;
  int restoreCalls = 0;

  @override
  bool get purchasesAvailable => true;

  @override
  Stream<Entitlements> entitlements() => Stream.value(Entitlements.premium);

  @override
  Future<PurchaseOutcome> purchase(PremiumPlan plan) async {
    lastPlan = plan;
    return lastOutcome = PurchaseOutcome.success;
  }

  @override
  Future<void> restorePurchases() async => restoreCalls++;
}

void main() {
  group('LocalOnlyBillingBackend', () {
    test('purchases unavailable, entitlements free, restore no-op',
        () async {
      const backend = LocalOnlyBillingBackend();
      expect(backend.purchasesAvailable, isFalse);
      expect(await backend.entitlements().first, same(Entitlements.free));
      expect(await backend.purchase(PremiumPlan.annual),
          PurchaseOutcome.unavailable);
      await backend.restorePurchases();
    });
  });

  group('entitlement providers', () {
    test('local-only resolves to free', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(premiumEntitlementsProvider.future);
      expect(container.read(isPremiumProvider), isFalse);
    });

    test('a premium backend flips isPremium', () async {
      final container = ProviderContainer(overrides: [
        billingBackendProvider.overrideWith((ref) => _PremiumBackend()),
      ]);
      addTearDown(container.dispose);
      await container.read(premiumEntitlementsProvider.future);
      expect(container.read(isPremiumProvider), isTrue);
    });
  });

  group('PremiumGate', () {
    Future<void> pumpGate(
      WidgetTester tester, {
      required bool premium,
      VoidCallback? onLockedTap,
    }) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [
          if (premium)
            billingBackendProvider.overrideWith((ref) => _PremiumBackend()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: PremiumGate(
              onLockedTap: onLockedTap,
              child: const Text('Insight card'),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('premium users see the content, no lock', (tester) async {
      await pumpGate(tester, premium: true);
      expect(find.text('Insight card'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline), findsNothing);
    });

    testWidgets('free users see the lock and it fires the paywall hook',
        (tester) async {
      var taps = 0;
      await pumpGate(tester, premium: false, onLockedTap: () => taps++);
      expect(find.text('Insight card'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);

      await tester.tap(find.byIcon(Icons.lock_outline));
      await tester.pump();
      expect(taps, 1);
    });
  });

  group('purchase flow through the backend seam', () {
    test('records plan and outcome, restore counts', () async {
      final backend = _PremiumBackend();
      final container = ProviderContainer(overrides: [
        billingBackendProvider.overrideWith((ref) => backend),
      ]);
      addTearDown(container.dispose);

      final outcome =
          await container.read(billingBackendProvider).purchase(PremiumPlan.monthly);
      expect(outcome, PurchaseOutcome.success);
      expect(backend.lastPlan, PremiumPlan.monthly);

      await container.read(billingBackendProvider).restorePurchases();
      expect(backend.restoreCalls, 1);
    });
  });
}