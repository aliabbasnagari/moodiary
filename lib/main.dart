import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import 'data/app_settings_repository.dart';
import 'data/repositories_provider.dart';
import 'l10n/app_localizations.dart';
import 'screens/mood_home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'state/onboarding_provider.dart';
import 'state/theme_mode_provider.dart';

/// Crash reporting activates only when compiled with a DSN:
/// `flutter build ... --dart-define=SENTRY_DSN=https://<key>@<host>/<id>`.
/// Without the define the app runs with reporting disabled — no network,
/// no secrets in the repo.
const String _sentryDsn = String.fromEnvironment('SENTRY_DSN');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Hydrate before the first frame so the right theme and the right entry
  // screen (onboarding vs. home) show immediately — no flicker. The two
  // loads run concurrently: one storage round-trip, not two.
  final appSettings = SharedPrefsAppSettingsRepository();
  final (initialTheme, onboardingDone) =
      await (appSettings.loadThemeMode(), appSettings.loadOnboardingDone()).wait;

  Widget app() => ProviderScope(
        overrides: [
          themeModeProvider.overrideWith((ref) => initialTheme),
          onboardingCompletedProvider.overrideWith((ref) => onboardingDone),
        ],
        child: const MoodiaryApp(),
      );

  if (_sentryDsn.isEmpty) {
    runApp(app());
    return;
  }

  await SentryFlutter.init(
    (options) {
      options.dsn = _sentryDsn;
      // Moodiary is local-first: keep crash reports anonymous too. Never
      // attach mood entries, notes, or user-identifying data.
      options.sendDefaultPii = false;
      // Performance + startup traces for a fifth of sessions — enough to
      // hold the cold-start budget (RELEASE.md) without burning quota.
      options.tracesSampleRate = 0.2;
    },
    appRunner: app,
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
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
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
                ref.read(appSettingsRepositoryProvider).saveOnboardingDone();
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
