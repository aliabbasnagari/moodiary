import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Lint-enforced guard for the Phase 6 exit criterion "zero hardcoded
/// user-facing strings in lib/".
///
/// Heuristic: a single-quoted literal of 3+ characters starting with a
/// letter/digit that is passed to `Text(...)` or a user-facing widget
/// parameter (tooltip/label/title/subtitle/hintText/labelText/message/
/// semanticLabel/emptyHint/text). Literals starting with `$` are
/// interpolations and DateFormat patterns never reach these parameters, so
/// both fall through cleanly.
///
/// The allowlist below is deliberately small and each entry carries its
/// reason — shrink it, never grow it, without a PHASES.md note.
const Map<String, String> _deferred = {
  'lib/main.dart':
      'MaterialApp window title — no Localizations context above MaterialApp',
  'lib/models/':
      'enum labels + achievement titles — wave 3 (model-label design)',
  'lib/screens/crisis_support_screen.dart':
      'safety copy — deferred until the ES/DE/HI translation-policy decision',
  'lib/screens/legal_screens.dart':
      'legal copy — deferred until policy decision + docs/*.html sync',
  'lib/services/reminder_service.dart':
      'OS notification copy — service layer has no BuildContext; wave 3',
  'lib/state/mood_forecast_provider.dart':
      'provider-generated forecast label — wave 3 (state-layer sentences)',
};

final RegExp _hardcoded = RegExp(
  r"(?:Text\(|tooltip:|label:|title:|subtitle:|hintText:|labelText:"
  r"|message:|semanticLabel:|emptyHint:|text:)\s*'([A-Za-z0-9][^']{2,})'",
);

void main() {
  test('no hardcoded user-facing strings outside the allowlist', () {
    final violations = <String>[];
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));

    for (final file in files) {
      final rel = file.path.replaceAll(r'\', '/');
      if (rel.contains('/l10n/')) continue;
      if (_deferred.keys.any(rel.contains)) continue;

      final text = file.readAsStringSync();
      for (final match in _hardcoded.allMatches(text)) {
        final line = '\n'.allMatches(text.substring(0, match.start)).length + 1;
        violations.add('$rel:$line: ${match.group(1)}');
      }
    }

    expect(
      violations,
      isEmpty,
      reason:
          'Hardcoded user-facing strings found — use context.l10n (see '
          'lib/l10n/app_en.arb), or add a reasoned entry to the guard '
          'allowlist in test/l10n_guard_test.dart:\n${violations.join('\n')}',
    );
  });
}