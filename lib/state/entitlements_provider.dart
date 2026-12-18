import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/billing_backend.dart';
import '../data/repositories_provider.dart';

/// Live premium entitlements from the billing backend.
///
/// QA/tests: override [billingBackendProvider] with a fake that emits
/// [Entitlements.premium] to unlock gated features.
final premiumEntitlementsProvider = StreamProvider<Entitlements>((ref) {
  return ref.watch(billingBackendProvider).entitlements();
});

/// True when premium is active. False while loading and in local-only mode
/// — the free experience is the default, never the degraded fallback.
final isPremiumProvider = Provider<bool>((ref) {
  return ref.watch(premiumEntitlementsProvider).valueOrNull?.isPremium ??
      false;
});