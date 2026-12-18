import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/entitlements_provider.dart';
import 'app_card.dart';

/// Wraps a premium feature: renders [child] as-is for premium users,
/// otherwise overlays a lock badge and fires [onLockedTap] (the paywall —
/// wired in Phase 3 when RevenueCat lands).
///
/// No feature is gated yet: in local-only mode everything stays free, so
/// the free experience is never degraded by monetization work (invariant
/// #2 in PHASES.md). Wiring gates onto features happens together with the
/// real billing backend.
class PremiumGate extends ConsumerWidget {
  const PremiumGate({super.key, required this.child, this.onLockedTap});

  final Widget child;
  final VoidCallback? onLockedTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(isPremiumProvider)) return child;

    return Stack(
      children: [
        child,
        Positioned(
          top: 6,
          right: 6,
          child: GestureDetector(
            onTap: onLockedTap,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: context.cardSurface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: context.hairline),
              ),
              child: Icon(
                Icons.lock_outline,
                size: 14,
                color: context.onSurfaceMuted,
              ),
            ),
          ),
        ),
      ],
    );
  }
}