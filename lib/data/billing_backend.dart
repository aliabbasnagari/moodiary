/// Premium entitlement state.
///
/// One premium tier (PHASES.md Phase 3: ~$3.99/mo or ~$29.99/yr, 7-day
/// trial, yearly-first). The ethical line is encoded too: the user's own
/// logged data and manual export stay free forever — entitlements only
/// unlock sync, advanced insights, and personalization.
class Entitlements {
  const Entitlements({required this.isPremium, this.expiresAt});

  /// Free-tier conveniences for tests and the local-only backend.
  static const Entitlements free = Entitlements(isPremium: false);
  static const Entitlements premium = Entitlements(isPremium: true);

  final bool isPremium;

  /// Subscription expiry, when the backend knows it.
  final DateTime? expiresAt;
}

/// The purchasable plans. Trial is store-side (attached to the first
/// purchase), not a separate plan.
enum PremiumPlan { monthly, annual }

/// Result of a purchase attempt. [unavailable] means no store SDK is wired
/// (local-only mode) — callers must degrade gracefully, never crash.
enum PurchaseOutcome { success, cancelled, unavailable }

/// Billing boundary — widgets never talk to a store SDK (RevenueCat)
/// directly. The real implementation wraps `in_app_purchase` and lands with
/// the RevenueCat project; until then the app runs local-only via
/// [LocalOnlyBillingBackend] (everything free, purchases unavailable).
abstract interface class BillingBackend {
  /// False while no store SDK is wired.
  bool get purchasesAvailable;

  /// Live entitlement state; re-emits on purchase, restore, expiry.
  Stream<Entitlements> entitlements();

  Future<PurchaseOutcome> purchase(PremiumPlan plan);

  Future<void> restorePurchases();
}

/// Local-only mode: no purchases, free forever.
class LocalOnlyBillingBackend implements BillingBackend {
  const LocalOnlyBillingBackend();

  @override
  bool get purchasesAvailable => false;

  @override
  Stream<Entitlements> entitlements() => Stream.value(Entitlements.free);

  @override
  Future<PurchaseOutcome> purchase(PremiumPlan plan) async =>
      PurchaseOutcome.unavailable;

  @override
  Future<void> restorePurchases() async {}
}