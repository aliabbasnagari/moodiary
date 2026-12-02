import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The app's light/dark preference, toggled from the app bar.
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.light);
