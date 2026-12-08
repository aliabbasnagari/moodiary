import 'package:flutter/material.dart';

/// The shared visual language for cards across the app.
///
/// Every card is built from [AppCard] so surface, radius, and border stay
/// consistent and adapt automatically to light/dark themes.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 16,
    this.borderColor,
    this.margin,
  });

  final Widget? child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? borderColor;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // A Material (not a decorated Container) so any ListTile/SwitchListTile
    // inside the card paints its background and ink splashes on this
    // Material instead of hitting an invisible-ink assertion.
    final card = Material(
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(
          color: borderColor ?? scheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Padding(
        padding: padding,
        child: child,
      ),
    );
    if (margin == null) return card;
    return Padding(padding: margin!, child: card);
  }
}

/// Theme-aware text/surface helpers so widgets never hard-code
/// brightness-specific colors.
extension AppTextTheme on BuildContext {
  /// Primary text color.
  Color get onSurface => Theme.of(this).colorScheme.onSurface;

  /// Secondary text (~60% of on-surface).
  Color get onSurfaceMuted =>
      Theme.of(this).colorScheme.onSurface.withValues(alpha: 0.6);

  /// Tertiary text (~40% of on-surface).
  Color get onSurfaceFaint =>
      Theme.of(this).colorScheme.onSurface.withValues(alpha: 0.4);

  /// Hairline for borders and dividers.
  Color get hairline => Theme.of(this).colorScheme.outlineVariant;

  /// The card surface color.
  Color get cardSurface => Theme.of(this).colorScheme.surfaceContainerLow;

  /// A faint tint of the on-surface color, for subtle inner panels.
  Color get faintTint =>
      Theme.of(this).colorScheme.onSurface.withValues(alpha: 0.05);

  /// Heading style used by card titles.
  TextStyle get cardTitle => Theme.of(this)
      .textTheme
      .titleMedium!
      .copyWith(fontWeight: FontWeight.w700);
}
