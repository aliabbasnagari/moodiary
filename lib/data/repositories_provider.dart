import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_settings_repository.dart';
import 'auth_backend.dart';
import 'billing_backend.dart';
import 'coping_repository.dart';
import 'goal_repository.dart';
import 'mood_repository.dart';
import 'sync_backend.dart';
import 'sync_engine.dart';

/// Dependency-injection seams for the data layer.
///
/// Everything defaults to the local SharedPreferences implementations, so
/// the app is 100% functional offline with no account. Tests (and future
/// sync builds) override these instead of touching storage directly.
final moodRepositoryProvider =
    Provider<MoodRepository>((ref) => SharedPrefsMoodRepository());

final goalRepositoryProvider =
    Provider<GoalRepository>((ref) => SharedPrefsGoalRepository());

final appSettingsRepositoryProvider = Provider<AppSettingsRepository>(
    (ref) => SharedPrefsAppSettingsRepository());

final copingRepositoryProvider =
    Provider<CopingRepository>((ref) => SharedPrefsCopingRepository());

/// Cloud backends — local-only until a Supabase project is wired in
/// (see auth_backend.dart for the decision rationale).
final authBackendProvider =
    Provider<AuthBackend>((ref) => const LocalOnlyAuthBackend());

final syncBackendProvider =
    Provider<SyncBackend>((ref) => const NoOpSyncBackend());

/// Billing — local-only (purchases unavailable, free forever) until the
/// RevenueCat backend is wired in (PHASES.md Phase 3).
final billingBackendProvider =
    Provider<BillingBackend>((ref) => const LocalOnlyBillingBackend());

/// Null-free by design: with the default [NoOpSyncBackend] every cycle
/// short-circuits, so local-only mode never touches storage.
final syncEngineProvider = Provider<SyncEngine>((ref) => SyncEngine(
      backend: ref.watch(syncBackendProvider),
      repository: ref.watch(moodRepositoryProvider),
    ));