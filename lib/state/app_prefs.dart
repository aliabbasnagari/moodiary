import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Centralized [SharedPreferences] keys and tiny async helpers.
///
/// Keeps the key strings in one place so `main()` (initial hydration), the
/// theme toggle, and the onboarding flow all read and write the same slots.
abstract final class AppPrefs {
  static const String themeModeKey = 'theme_mode';
  static const String onboardingKey = 'onboarding_completed';

  static Future<ThemeMode> loadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(themeModeKey) == 'dark'
        ? ThemeMode.dark
        : ThemeMode.light;
  }

  static Future<void> saveThemeMode(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        themeModeKey, mode == ThemeMode.dark ? 'dark' : 'light');
  }

  static Future<bool> loadOnboardingDone() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(onboardingKey) ?? false;
  }

  static Future<void> saveOnboardingDone() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(onboardingKey, true);
  }
}
