import 'dart:math';

/// Lightweight in-app feature flags + A/B experiment assignment
/// (PHASES.md Phase 6).
///
/// Three layers, highest priority wins:
///
/// 1. QA overrides persisted in SharedPreferences (dev/test tooling),
/// 2. build-time `--dart-define=FLAGS=name=true,name2=false`,
/// 3. safe defaults baked into [AppFlag].
///
/// Invariant #2 holds by construction: every flag's off state is today's
/// shipped behaviour, so the free, local-first experience is never
/// degraded by a flag. Experiments assign a stable variant per install:
/// the install id is generated once and persisted, and the variant is a
/// pure function of (install id, experiment), so the same user always
/// sees the same variant across launches. Readout rides on analytics
/// when the experiment's surface (paywall, AI summaries) lands.

/// Boolean feature flags.
enum AppFlag {
  /// Activates premium gating (lock badges on premium surfaces). Stays
  /// off until the RevenueCat backend and paywall exist — a lock nobody
  /// can open is worse than no lock.
  premiumGatesEnabled(false),

  /// Rollout switch for AI weekly summaries (PHASES.md Phase 4).
  aiSummaries(false),
  ;

  const AppFlag(this.defaultValue);

  final bool defaultValue;
}

/// Registered experiments: name -> variant list.
const Map<String, List<String>> kRegisteredExperiments = {
  'paywallVariant': ['control', 'yearlyFirst'],
};

/// Parses a `--dart-define=FLAGS=...` payload (`name=true,name2=false`).
/// Unknown flag names and malformed pairs are ignored.
Map<AppFlag, bool> parseFlagDefines(String raw) {
  final result = <AppFlag, bool>{};
  for (final pair in raw.split(',')) {
    final eq = pair.indexOf('=');
    if (eq <= 0) continue;
    final name = pair.substring(0, eq).trim();
    final value = pair.substring(eq + 1).trim().toLowerCase();
    AppFlag? flag;
    for (final candidate in AppFlag.values) {
      if (candidate.name == name) {
        flag = candidate;
        break;
      }
    }
    if (flag == null) continue;
    result[flag] = value == 'true' || value == '1';
  }
  return result;
}

/// Stable experiment variant for [installId] — FNV-1a over
/// "installId|experiment", so assignment survives restarts without
/// storing anything per experiment. Null for unregistered experiments.
String? assignVariant(String installId, String experiment) {
  final variants = kRegisteredExperiments[experiment];
  if (variants == null || variants.isEmpty) return null;
  var hash = 0x811c9dc5;
  for (final unit in '$installId|$experiment'.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return variants[hash % variants.length];
}

/// UUID v4 via [Random.secure] — same scheme as mood entry ids.
String newInstallId() {
  final rng = Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // RFC 4122 variant
  String hex(int b) => b.toRadixString(16).padLeft(2, '0');
  final h = bytes.map(hex).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-'
      '${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

/// Immutable snapshot of flag state and experiment assignments.
class FeatureFlags {
  const FeatureFlags({
    this.defineOverrides = const {},
    this.qaOverrides = const {},
    this.assignments = const {},
  });

  /// Parsed `--dart-define=FLAGS=` payload.
  final Map<AppFlag, bool> defineOverrides;

  /// Persisted QA overrides (highest priority).
  final Map<AppFlag, bool> qaOverrides;

  /// experiment name -> assigned variant.
  final Map<String, String> assignments;

  bool isEnabled(AppFlag flag) =>
      qaOverrides[flag] ?? defineOverrides[flag] ?? flag.defaultValue;

  String? variantOf(String experiment) => assignments[experiment];

  FeatureFlags withQaOverride(AppFlag flag, bool? value) {
    final overrides = Map<AppFlag, bool>.of(qaOverrides);
    if (value == null) {
      overrides.remove(flag);
    } else {
      overrides[flag] = value;
    }
    return FeatureFlags(
      defineOverrides: defineOverrides,
      qaOverrides: overrides,
      assignments: assignments,
    );
  }

  FeatureFlags withQaOverrides(Map<AppFlag, bool> overrides) =>
      FeatureFlags(
        defineOverrides: defineOverrides,
        qaOverrides: Map<AppFlag, bool>.of(overrides),
        assignments: assignments,
      );

  FeatureFlags withAssignments(Map<String, String> next) => FeatureFlags(
        defineOverrides: defineOverrides,
        qaOverrides: qaOverrides,
        assignments: Map<String, String>.of(next),
      );
}