# Moodiary Release Checklist

Working agreement: nothing ships without this checklist, and every item is
either automated (CI) or listed here. Decisions below are already made —
follow them rather than re-litigating.

## One-time setup

### 1. Android signing
- Generate an upload keystore (keep it offline; **losing it means losing the
  ability to update the app on any store**):
  `keytool -genkey -v -keystore upload-keystore.jks -alias moodiary -keyalg RSA -keysize 2048 -validity 10000`
- Create `android/key.properties` (never committed — `android/.gitignore`
  covers it plus `*.jks` / `*.keystore`):
  ```properties
  storePassword=…
  keyPassword=…
  keyAlias=moodiary
  storeFile=/absolute/path/to/upload-keystore.jks
  ```
- `android/app/build.gradle.kts` picks the file up automatically; without it,
  release builds fall back to debug keys (local `--release` runs still work).
- The app id is `com.aliabbasnagari.moodiary` on every platform (moved off the
  `com.example` placeholder — pre-launch, so no migration concerns). Stores
  treat it as a brand-new app; never upload an old-ID build afterwards.

### 2. Crash reporting (Sentry)
- Create a Sentry project (platform: Flutter), copy the DSN.
- Builds include crash reporting only with the define:
  `flutter build appbundle --release --dart-define=SENTRY_DSN=https://<key>@<host>/<id>`
- No define → Sentry stays fully disabled (no network, no secrets in repo).
- With the DSN, performance + startup traces run at 20% sampling
  (`tracesSampleRate` in `main.dart`). Cold-start budget: first frame < 2s on
  a mid-range Android — watch the startup traces in Sentry's Performance tab
  before promoting a build.
- Privacy rule: crash reports must never carry mood data. `sendDefaultPii`
  is off in `main.dart`; keep it that way and don't add breadcrumbs with
  entry content.

### 3. Hosting the legal pages
- GitHub → repo Settings → Pages → Source: **Deploy from a branch**, branch
  `master`, folder **/docs**. The pages then live at
  `https://aliabbasnagari.github.io/moodiary/privacy.html` and `…/terms.html`
  — use these as the store-listing privacy-policy and terms URLs.
- Source of truth is `lib/screens/legal_screens.dart`; when it changes, update
  `docs/*.html` to match (including the effective date).

### 4. Feature flags & experiments
- Build-time overrides: `--dart-define=FLAGS=premiumGatesEnabled=true`
  (comma-separated `name=value` pairs; `1`/`true` are on, anything else off).
  Unknown names are ignored. No define → every flag keeps its safe default
  (all off = today's shipped behaviour).
- Flag definitions live in `lib/data/feature_flags.dart`; QA overrides can be
  persisted per-device (`feature_flag_overrides_v1` in SharedPreferences) for
  testing without a special build.
- A/B experiments assign a stable variant per install (persisted install id +
  hash); see `kRegisteredExperiments`. Flip `premiumGatesEnabled` only once
  the RevenueCat backend and paywall ship — never show a lock nobody can open.

## Every release

- [ ] Bump `pubspec.yaml` version (`X.Y.Z+build`); increment the build number
      on every store upload.
- [ ] `flutter analyze` and `flutter test` green locally; CI green on master.
- [ ] Legal screens + `docs/*.html` in sync; Sentry disclosure still accurate.
- [ ] Device smoke test: log a mood, reminder fires, export/backup/restore
      round-trip, crisis links open, dark mode renders.
- [ ] Android: `flutter build appbundle --release` (with DSN) → upload to an
      internal testing track before production.
- [ ] iOS (needs macOS + Apple Developer account): set signing team in Xcode,
      bundle ids already `com.aliabbasnagari.moodiary[.RunnerTests]`, then
      `flutter build ipa`.
- [ ] Store listing: screenshots, description, privacy URL above.
- [ ] Data Safety / privacy questionnaire:
      - no account, no analytics, no ads;
      - with Sentry enabled, declare **crash logs / diagnostics** (technical
        device data only); mood entries stay "not collected";
      - health category: app is explicitly a self-care tool, not medical
        advice; crisis resources are in-app.
- [ ] Staged rollout ~10%, watch Sentry for a day, then 100%.

## Environment notes

- Windows dev machines need **Developer Mode** for plugin symlinks; without
  it `flutter run -d windows` and `flutter pub add` fail (plain `pub get` and
  `flutter test` are fine). Add dependencies by editing `pubspec.yaml` and
  running `flutter pub get` when that happens.