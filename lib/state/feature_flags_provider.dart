import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/feature_flags.dart';

const String _kQaOverridesKey = 'feature_flag_overrides_v1';
const String _kInstallIdKey = 'install_id_v1';

/// Owns the [FeatureFlags] snapshot.
///
/// Build-time defines apply synchronously at construction; QA overrides,
/// the install id, and experiment assignments hydrate from storage once
/// ([whenLoaded] completes). Widgets read flags synchronously — the
/// pre-hydration frame sees defaults + defines, which is the shipped
/// behaviour, so hydration can only ever *add* QA overrides or an
/// assignment on the next rebuild.
class FeatureFlagsNotifier extends StateNotifier<FeatureFlags> {
  FeatureFlagsNotifier()
      : super(FeatureFlags(
          defineOverrides:
              parseFlagDefines(const String.fromEnvironment('FLAGS')),
        )) {
    _ready = _hydrate();
  }

  late final Future<void> _ready;

  /// Completes once persisted QA overrides, the install id, and the
  /// experiment assignments have been loaded.
  Future<void> get whenLoaded => _ready;

  Future<void> _hydrate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final qa = <AppFlag, bool>{};
      final raw = prefs.getString(_kQaOverridesKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            final flag = _flagByName(entry.key.toString());
            final value = entry.value;
            if (flag != null && value is bool) qa[flag] = value;
          }
        }
      }
      var installId = prefs.getString(_kInstallIdKey);
      if (installId == null || installId.isEmpty) {
        installId = newInstallId();
        await prefs.setString(_kInstallIdKey, installId);
      }
      final assignments = <String, String>{};
      for (final experiment in kRegisteredExperiments.keys) {
        final variant = assignVariant(installId, experiment);
        if (variant != null) assignments[experiment] = variant;
      }
      state = state
          .withAssignments(assignments)
          .withQaOverrides(qa);
    } catch (_) {
      // Storage unavailable: defaults + defines stay in effect.
    }
  }

  /// QA/test tooling: persist (or clear, when [value] is null) an
  /// override for [flag].
  Future<void> setQaOverride(AppFlag flag, bool? value) async {
    state = state.withQaOverride(flag, value);
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = <String, bool>{
        for (final entry in state.qaOverrides.entries)
          entry.key.name: entry.value,
      };
      await prefs.setString(_kQaOverridesKey, jsonEncode(encoded));
    } catch (_) {
      // Storage unavailable: the override stays in memory for this run.
    }
  }
}

AppFlag? _flagByName(String name) {
  for (final flag in AppFlag.values) {
    if (flag.name == name) return flag;
  }
  return null;
}

/// The live flag snapshot. Lazy like the rest of the app's state: the
/// first widget that watches a flag kicks off hydration.
final featureFlagsProvider =
    StateNotifierProvider<FeatureFlagsNotifier, FeatureFlags>((ref) {
  return FeatureFlagsNotifier();
});