import 'package:flutter/widgets.dart';

import 'app_localizations.dart';

/// Convenience accessor so call sites read `context.l10n.someString`.
///
/// The generated [AppLocalizations.of] is nullable; this extension is the
/// single place that handles the null (only reachable above a
/// [MaterialApp] without the delegate wired, which is a setup bug).
extension AppLocalizationsContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this)!;
}