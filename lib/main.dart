import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'screens/mood_home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'state/app_prefs.dart';
import 'state/onboarding_provider.dart';
import 'state/theme_mode_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Hydrate before the first frame so the right theme and the right entry
  // screen (onboarding vs. home) show immediately — no flicker.
  final initialTheme = await AppPrefs.loadThemeMode();
  final onboardingDone = await AppPrefs.loadOnboardingDone();

  runApp(
    ProviderScope(
      overrides: [
        themeModeProvider.overrideWith((ref) => initialTheme),
        onboardingCompletedProvider.overrideWith((ref) => onboardingDone),
      ],
      child: const MoodiaryApp(),
    ),
  );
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
    final onboardingDone = ref.watch(onboardingCompletedProvider);
    return MaterialApp(
      title: 'Moodiary',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const AppScrollBehavior(),
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: themeMode,
      home: onboardingDone
          ? const MoodHomeScreen()
          : OnboardingScreen(
              onDone: () {
                // Flip the flag so the app rebuilds to the home screen, and
                // persist it so it isn't shown again.
                ref.read(onboardingCompletedProvider.notifier).state = true;
                AppPrefs.saveOnboardingDone();
              },
            ),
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
