import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'screens/mood_home_screen.dart';
import 'state/theme_mode_provider.dart';

void main() {
  runApp(const ProviderScope(child: MoodiaryApp()));
}

/// Warm gold seed for both light and dark themes.
const Color _kSeed = Color(0xFFFFC857);

/// Light theme: the original warm cream look.
ThemeData get lightTheme => ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: _kSeed),
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xFFFDF8F2),
    );

/// Dark theme: a warm charcoal that pairs with the gold accents.
ThemeData get darkTheme => ThemeData(
      colorScheme:
          ColorScheme.fromSeed(seedColor: _kSeed, brightness: Brightness.dark),
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xFF221F1A),
    );

class MoodiaryApp extends ConsumerWidget {
  const MoodiaryApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp(
      title: 'Moodiary',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const AppScrollBehavior(),
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: themeMode,
      home: const MoodHomeScreen(),
    );
  }
}

class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}

