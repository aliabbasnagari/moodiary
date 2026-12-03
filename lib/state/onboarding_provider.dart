import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the first-run onboarding has been completed.
///
/// The initial value is set in `main()` via a provider override (read from
/// [SharedPreferences]) so the correct screen shows from the very first frame
/// — no flicker between the home screen and the onboarding flow.
///
/// The default here is `true` so a plain `ProviderScope(child: MoodiaryApp())`
/// (as used by the test-suite) skips straight to the home screen.
final onboardingCompletedProvider = StateProvider<bool>((ref) => true);
