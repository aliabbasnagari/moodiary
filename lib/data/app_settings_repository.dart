import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persistence boundary for app-level preferences (theme, onboarding).
abstract interface class AppSettingsRepository {
  Future<ThemeMode> loadThemeMode();

  Future<void> saveThemeMode(ThemeMode mode);

  Future<bool> loadOnboardingDone();

  Future<void> saveOnboardingDone();
}

/// [SharedPreferences]-backed [AppSettingsRepository].
class SharedPrefsAppSettingsRepository implements AppSettingsRepository {
  static const String themeModeKey = 'theme_mode';
  static const String onboardingKey = 'onboarding_completed';

  SharedPreferences? _prefs;

  Future<SharedPreferences> _instance() async =>
      _prefs ??= await SharedPreferences.getInstance();

  @override
  Future<ThemeMode> loadThemeMode() async {
    try {
      final prefs = await _instance();
      return switch (prefs.getString(themeModeKey)) {
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        _ => ThemeMode.light,
      };
    } catch (_) {
      return ThemeMode.light;
    }
  }

  @override
  Future<void> saveThemeMode(ThemeMode mode) async {
    try {
      final prefs = await _instance();
      // mode.name is 'light' | 'dark' | 'system' — old two-value payloads
      // keep parsing, so this stays backward-compatible.
      await prefs.setString(themeModeKey, mode.name);
    } catch (_) {}
  }

  @override
  Future<bool> loadOnboardingDone() async {
    try {
      final prefs = await _instance();
      return prefs.getBool(onboardingKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> saveOnboardingDone() async {
    try {
      final prefs = await _instance();
      await prefs.setBool(onboardingKey, true);
    } catch (_) {}
  }
}