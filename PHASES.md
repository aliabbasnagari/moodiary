# Moodiary — Commercialization Roadmap

Turning the current local-first mood tracker into a feature-rich commercial app.
Every phase is scoped to ship **end-to-end**: feature + tests + compliance done,
releasable to real users before the next phase starts. No phase leaves the app
in a broken or half-shipped state.

---

## Where we are today (baseline)

**Shipped & tested (113 widget/unit tests, analyzer clean):**

| Area | What exists |
|---|---|
| Logging | 5 custom-painted mood faces, notes, prompts, 10 trigger tags, edit/delete + undo |
| History | Timeline, journal with mood filters, week mood strip |
| Insights | Trend chart (14/30d), calendar heatmap, weekly recap, trigger insights, recovery patterns, highlights |
| Motivation | Streaks, achievements + hero celebration, daily logging goal with progress ring |
| Forecasting | Heuristic mood forecast + accuracy tracking (pending → finalized snapshots) |
| Reminders | Local daily nudge (Android/Windows via `flutter_local_notifications`), time picker, test notification |
| Data | Text/CSV export, versioned JSON backup + restore with undo, share fallback to clipboard |
| App | Onboarding, dark mode, Settings hub, Material 3 warm theme, Riverpod state |

**Architecture:** Flutter + Riverpod (`StateNotifierProvider`), all storage in
`SharedPreferences` (`mood_entries_v1`, goals, prefs, snapshots, reminders),
all graphics via `CustomPainter` (zero image assets).

**What's missing to be commercial:** accounts & sync, monetization, cloud-grade
data layer, store/launch infrastructure (CI, crash reporting, compliance),
accessibility, localization, health-platform integration, engagement loops
beyond local notifications.

**Sizing legend:** S = ≤2–3 days, M = ≤1 week, L = 1–3 weeks (solo dev,
end-to-end incl. tests). Estimates are ordering aids, not promises.

---

## Phase 1 — Launch Foundations: safety, compliance, ops

*Why first:* store review gates and user trust. A mental-health app without
crisis resources, a privacy policy, and crash reporting cannot launch — and
nothing else matters until it can.

**Status (2026-12-14):** ✅ CI workflow created (`.github/workflows/ci.yml` —
analyze + test on PR/push to master; build jobs await signing secrets).
✅ Crisis & SOS screen shipped (home footer + Settings row; never gated).
✅ In-app Privacy Policy & Terms screens shipped with onboarding links;
hosted static copies live in `docs/` (publish via Pages, see RELEASE.md).
✅ Accessibility pass: picker faces are labelled buttons, timeline cards
announce the mood, calendar days announce date/mood (future days inert),
trend chart gets a text summary (see `test/accessibility_test.dart`).
✅ Crash reporting scaffolded: `sentry_flutter` activates only with
`--dart-define=SENTRY_DSN` (disabled by default; policy discloses it).
✅ App id moved off `com.example` on all platforms; Android release signing
reads `android/key.properties` when present; `RELEASE.md` is the launch runbook.
⏳ Remaining (account-bound, in RELEASE.md): create keystore + key.properties,
create Sentry project, enable GitHub Pages, store listings.

| Item | Size | Detail |
|---|---|---|
| Crisis & SOS resources | S | Always-reachable help: a "Need help now?" entry on the home screen + Settings, linking regional helplines (988 US; international list via findahelpline). Never gated, never paywalled. Clear "not medical advice" disclaimer in onboarding + footer. |
| Legal & store declarations | M | Privacy policy + terms hosted; Apple privacy manifest (`PrivacyInfo.xcprivacy`), Google Data Safety form, health-app declarations. Data inventory: what's stored, where, who can see it (currently: nothing leaves the device — that's a selling point). |
| CI pipeline | S | GitHub Actions: `flutter analyze` + `flutter test` on every PR; nightly beta build. Required checks before merge. |
| Crash reporting + analytics | S–M | Sentry (crashes, non-fatal, performance traces). Event taxonomy doc: `mood_logged`, `entry_edited`, `export_used`, `reminder_enabled`, `goal_set`, `paywall_viewed`, … Privacy-respecting, no PII in events. |
| Accessibility pass | M | `Semantics` labels on faces/picker/timeline (custom painters are invisible to screen readers today), tap targets ≥48px, contrast audit in both themes, TalkBack/VoiceOver walkthrough of the 5 core flows. |
| Release engineering | S | Versioning scheme (`x.y.z+build`), signing/keystore secured off-repo, Play internal track + TestFlight beta, release checklist doc. |

**Exit criteria**
- [ ] Crisis resources reachable ≤2 taps from anywhere, in every build flavor
- [ ] Privacy policy linked in-app (onboarding, Settings) and in both store listings
- [ ] CI green-gates PRs; beta builds auto-produced
- [ ] A screen-reader user can log a mood, browse the timeline, and export without sighted help
- [ ] Crash-free sessions ≥99.5% across the beta cohort

---

## Phase 2 — Accounts, cloud sync & data-layer refactor

*Why:* multi-device sync is the #1 commercial expectation and the foundation
for premium gating, retention (cross-device continuity), and store-mandated
account deletion. Doing it before heavy monetization avoids gating features
twice.

**Key decision:** Supabase (Postgres + auth + RLS, self-hostable) vs Firebase
(Auth + Firestore). Either works; pick one and encode it in an
`AuthBackend` abstraction so the UI never talks to the SDK directly.

**Status (2026-12-16) — decided: Supabase** (self-hostable Postgres, RLS
enforces per-user isolation server-side, SQL fits the relational mood data,
free tier covers beta). ✅ Repository layer shipped: `MoodRepository` /
`GoalRepository` / `AppSettingsRepository` interfaces in `lib/data/` with
SharedPreferences implementations, injected via Riverpod providers; all
notifiers rewired — zero behavior change. ✅ Sync-ready model: UUID v4 entry
ids, `updatedAt` (LWW cursor), `deletedAt` tombstones persisted separately
(`mood_tombstones_v1`); undo + backup-restore clear stale tombstones;
serializer v2 stays backward-compatible with v1 payloads. ✅ `AuthBackend` /
`SyncBackend` interfaces with `LocalOnlyAuthBackend` + `NoOpSyncBackend` —
app is 100% functional offline with no account. ✅ Sync engine skeleton:
`SyncEngine.syncOnce()` (pull → last-writer-wins merge by `updatedAt` →
persist → push; idempotent, cursor-based), timestamped tombstones so deletes
and undos converge across devices, `InMemorySyncBackend` for multi-device
tests (8 sync scenarios; suite: 140 tests green). ✅ Cursor comparisons made
inclusive (`>=`) — coarse clocks can stamp the same tick twice, and a tied
entry must never be stranded between push and pull.
⏳ Remaining (account-bound): Supabase project + SDK behind the interfaces,
engine lifecycle hooks (sync on foreground/resume, persisted cursor), auth UI
with `flutter_secure_storage`, migration/device-link flow, account-deletion
UI.

| Item | Size | Detail |
|---|---|---|
| Repository layer | L | Introduce `MoodRepository` / `GoalRepository` / `PrefsRepository` interfaces; rewire existing providers (`mood_entries_provider.dart` etc.) to them. Local implementation = today's SharedPreferences (keeps the app fully functional offline and free). This refactor is the keystone of the whole phase. |
| Auth | M–L | Email OTP + Google + Apple sign-in (Sign in with Apple is required when offering other third-party logins). Session tokens in `flutter_secure_storage`, never SharedPreferences. |
| Sync engine | L | Offline-first write queue; sync on launch/resume/foreground; entry-level last-writer-wins by `updatedAt` + tombstones for deletes (current model has no soft deletes — add them); idempotent retries. |
| Migration & device link | M | On first sign-in, upload local entries (dedupe by entry id); on second device, pull + merge. Never destroy local data without an explicit confirm. |
| UUID entry ids | S | `_generateId` uses microsecond timestamps — collisions are possible under sync. Mint UUIDs for new entries; keep old ids stable. |
| Account deletion + portability | S–M | In-app delete account (store requirement) → wipes cloud + local after confirm; JSON backup/restore already exists and doubles as the portability story. |
| Cloud backup premium hook | S | Auto-backup toggle in Settings → Your data (gated later in Phase 3); manual JSON export stays free forever. |

**Exit criteria**
- [ ] Log on device A → appears on device B within one foreground cycle, offline writes converge
- [ ] Sign out / delete account fully removes cloud data (verified in the backend console)
- [ ] App 100% functional with no network and no account (free local mode)
- [ ] All new code behind repository interfaces; existing 113 tests still green + new sync tests (conflict, tombstone, retry)

---

## Phase 3 — Monetization

*Why:* revenue. Structure it around the privacy positioning: **local mode free
forever; premium = sync + advanced intelligence + personalization.**

| Item | Size | Detail |
|---|---|---|
| Billing abstraction | M | RevenueCat (fastest cross-platform: receipts, entitlements, restore, web purchasing) wrapping `in_app_purchase`. Never call store SDKs from widgets. |
| Tier design | S | Free: logging, timeline, journal, basic streaks/goals, text+CSV+JSON export, dark mode. **Premium (~$3.99/mo or ~$29.99/yr, 7-day trial):** cloud sync multi-device, calendar heatmap + all insight cards, AI summaries (Phase 4), smart reminders (Phase 5), custom themes/faces, unlimited history exports. *Ethical line: never hold the user's own logged data hostage — export stays free.* |
| Paywall | M | `PaywallScreen` with tier comparison, trial CTA, restore-purchases, legal links; shown from feature gates + Settings ("Moodiary Premium" row). |
| Entitlement gating | M | `premiumEntitlementsProvider` (stream from RevenueCat); gate widgets read it. Debug override flag for QA. |
| Store listings | M | Screenshots (phone + tablet), short/long descriptions, keywords for ASO, price testing via store consoles. |

**Exit criteria**
- [ ] Sandbox purchase → premium features unlock; restore on fresh install re-locks correctly
- [ ] Expired/canceled subscription downgrades cleanly (data stays, gates re-close)
- [ ] Paywall reachable from ≥3 natural moments (settings, insight card tap, sync prompt) with ≤1 interruption per session
- [ ] Revenue events in analytics; refund/cancel webhooks handled server-side

**Status (2026-12-18):** ✅ Billing abstraction shipped: `BillingBackend`
interface + `Entitlements` / `PremiumPlan` / `PurchaseOutcome`
(`lib/data/billing_backend.dart`), `LocalOnlyBillingBackend` default —
purchases unavailable, free forever (invariant #2). ✅
`premiumEntitlementsProvider` (StreamProvider) + `isPremiumProvider` +
`PremiumGate` widget (lock badge, paywall hook); `billingBackendProvider`
DI override is the QA/debug premium path. Suite: 146 tests green (6 new).
Tier design confirmed: single premium (~$3.99/mo or ~$29.99/yr, 7-day
trial, yearly-first per risk register); data + export always free.
⏳ Remaining (account-bound): RevenueCat project + keys, store-SDK backend
implementation, `PaywallScreen`, wiring gates onto premium features
(heatmap, insight cards), store listings + pricing tests.

---

## Phase 4 — Intelligence & health integration

*Why:* the defensible premium value. Generic mood trackers are commodity;
correlated insight is not.

| Item | Size | Detail |
|---|---|---|
| Health platform integration | L | `health` package → HealthKit (iOS) + Health Connect (Android): sleep duration, steps, heart-rate variability, mindfulness minutes. Read-only, opt-in per permission, clearly explained. |
| Correlation engine | M | Extend `insights_provider`/`recovery_provider` patterns: mood vs sleep hours, exercise days vs mood, weekday seasonality. Surface as new premium insight cards with honest "correlation ≠ causation" language. |
| Coping library (CBT-informed) | M | "What helps" content: breathing exercise (animated with existing painter skills), grounding 5-4-3-2-1, thought-record micro-journal linked to entries. Curated, static, offline — no medical claims. |
| AI weekly summaries (optional) | M–L | Server-side LLM call over the user's own recap data (already computed in `weekly_recap_provider`). Strict guardrails: no diagnosis, no dosage, crisis-keyword escalation to Phase-1 resources, PII redaction, cost cap per user. Ship behind a feature flag; opt-in only. |
| Forecast v2 | M | Feed health signals + learned personal baseline into `mood_forecast_provider`; keep the accuracy-scored snapshot pipeline as the honest feedback loop. |

**Exit criteria**
- [ ] Sleep/mood correlation card renders from real HealthKit/Health Connect data (mocked in tests, verified on devices)
- [ ] Coping tools reachable from a low-mood day and from the forecast card; completion tracked
- [ ] AI summaries (if shipped) pass a guardrail test suite incl. crisis-escalation cases; every summary links the underlying data
- [ ] All health data stays on-device unless the user explicitly enables AI summaries

**Status (2026-12-18):** ✅ Coping library shipped: `CopingTool` (box
breathing / 5-4-3-2-1 grounding / thought record) with curated static guides
(`coping_content.dart` — offline, non-clinical), `CopingRepository` (daily
completion counts + thought-record journal), `copingProvider` /
`thoughtRecordsProvider` / `todayMoodProvider`. ✅ Screens: library, animated
box breathing (CustomPainter circle, 4 rounds = one session), grounding
checklist, thought-record form that saves to the journal **and** appends the
balanced thought to today's entry note. ✅ Entry points per exit criteria:
home support banner (only when today's mood is low, session-dismissible) and
a "Feeling low? Try a coping tool" link on the forecast card; crisis
resources one tap away. Suite: 160 tests green.
⏳ Remaining: health platform integration, correlation engine, AI summaries
(account/device-bound); copy polish in Phase 6.

---

## Phase 5 — Engagement & retention

*Why:* retention is what makes subscriptions survive month 2+.

| Item | Size | Detail |
|---|---|---|
| Smart reminders | M | Learn the user's typical logging hour from entry timestamps; propose adaptive nudge times in the existing reminder sheet (keep manual time override). Premium. |
| Push digests | M | Weekly recap push (FCM/APNs via the same backend as Phase 2) — "Your week in moods" deep-linking into the recap card. Frequency cap, one-tap unsubscribe, never after 9pm local. |
| Streak protection | S–M | "Streak freeze" earned by goal completion; grace-day mechanics in the existing streak logic; celebration moments (haptics + painter animations). |
| Home-screen widgets | M | iOS widget + Android widget via `home_widget`: today's face, current streak, quick-log shortcut. Strong daily-reentry hook. |
| Onboarding personalization | S–M | 3-question tailoring (goal focus, reminder opt-in, theme pick) feeding the existing onboarding flow; raises first-week logging rate. |
| Referral loop | S | "Share a week of your diary" (reuses text export) with a invite code; both sides get a premium trial month. |

**Exit criteria**
- [ ] D7 retention improves measurably in the beta cohort vs Phase-3 baseline (analytics-defined)
- [ ] Widgets update within 15 min of a log; quick-log works from cold start
- [ ] Push opt-in ≥30% of premium users with unsubscribe rate <5%

**Status (2026-12-21):** ✅ Streak protection shipped — derived "streak
freeze" model (no wallet state to desync): when the weekly goal is met in a
calendar week (Mon–Sun), missed days inside that week become grace days that
keep a live streak alive without inflating its length; applied to current
and longest streaks (`MoodStats.compute(weeklyGoal:)` + `protectedDays`),
fed from the user's goal via `moodStatsProvider`. The streak hero shows a
freeze chip ("N missed days covered — your weekly goal kept the streak
alive"). Also fixed a latent timeline overflow the new fixtures exposed: the
date chip now ellipsizes instead of overflowing the card under long labels
or large text scales. ✅ Smart reminders shipped:
`LogSchedule.learnTypicalMinutes` — pure, wrap-safe (circular-mean) learning
of the typical logging time from entry timestamps, with evidence gates
(≥5 entries, ≥3 distinct days, 30-day lookback, concentration floor) and a
15-minute snap; `typicalLogTimeProvider` maps it to a `TimeOfDay`, and the
shared reminder body proposes "You usually log around X" with one-tap apply
while keeping the manual picker (premium gating activates with RevenueCat).
✅ Onboarding personalization shipped: a fourth "Make it yours" page in the
existing 3-page flow — goal-focus chips (daily vs. weekly, written straight
to `goalsProvider`), a reminder opt-in switch (applied on "Start my diary"
via `whenLoaded` so the OS permission prompt lands at a decided moment and
never clobbers the persisted load), and a Light/Dark/System theme pick
(`AppSettingsRepository` now persists all three modes; old two-value payloads
keep parsing). Everything stays editable later in Settings; Skip changes
nothing. Suite: 176 tests green.
⏳ Remaining: push digests + referral loop (account-bound); home-screen
widgets (device/plugin).

---

## Phase 6 — Scale & polish (ongoing)

| Item | Size | Detail |
|---|---|---|
| Localization | L | Extract all hardcoded strings to arb files (they're inline in widgets today — do this in one dedicated refactor), then ship ES/DE/HI as first locales; date/number via existing `intl`. |
| Large screens | M | Tablet/foldable layouts: the settings + stats columns are phone-first; use the existing `maxWidth: 760` pattern deliberately (master-detail on tablets). |
| Performance | S–M | Profile list-heavy tabs (timeline/journal) with `const` widgets + itembuilders where needed; chart repaint profiling; startup trace budget via Sentry performance. |
| Feature flags + A/B | M | Remote config (or lightweight in-app flag service) for paywall variants, reminder cadence, AI summary rollout; experiment readout in analytics. |
| Beta/release channels | S | Play internal → closed → open tracks; TestFlight phases; crash-gated promotion between tracks. |

**Exit criteria**
- [ ] Zero hardcoded user-facing strings in `lib/` (lint-enforced)
- [ ] Cold start < 2s on a mid-range Android; jank rate < 1% on core flows
- [ ] One live A/B experiment running with a documented readout plan

**Status (2026-12-28):** ✅ Large screens shipped: deliberate two-family
responsive layout via shared constants in `lib/widgets/responsive.dart`.
Dashboard screens (home body, Settings) widen to a 1000px cap at ≥900dp
window width; the stats card grid splits into two columns at ≥840dp of
content width (`_StatsTab` LayoutBuilder + Wrap), and Settings sections
flow two-up the same way. Vertical text flows — the home Log tab and the
journal Entries list — keep the 760px reading column inside the wide body,
and text-centric screens (legal, crisis, weekly report, thought record,
grounding, breathing) stay capped at every size, per the "deliberate"
guidance. Fixed a real narrow-width overflow the grid exposed: the weekly
recap's Best/Hardest day chips are now `Flexible` and wrap instead of
overflowing. Phone-width rendering is pixel-identical to before (all
thresholds sit above the 800dp test surface), so the existing suite needed
no changes; `test/large_screen_test.dart` covers the wide stats grid, wide
Settings, single-column fallbacks at phone and foldable widths, and the
reading-column caps. ✅ Feature flags + A/B shipped: lightweight in-app flag
service (`lib/data/feature_flags.dart` + `featureFlagsProvider`) — three
layers (persisted QA overrides > `--dart-define=FLAGS=` > safe defaults, all
off by default so invariant #2 holds by construction), plus stable per-install
experiment assignment (persisted install id + FNV-1a hash, sticky across
launches) with `paywallVariant` registered for the future paywall. First
consumer wired: `premiumGatesEnabled` hides the smart-reminder suggestion for
non-premium users once gating activates (off today = shipped behaviour;
flag-on/premium/free paths all tested). Documented in RELEASE.md §4. ✅
Performance pass shipped: `Reveal` now wraps its stagger cascade in a
`RepaintBoundary` (eight simultaneous opacity/translate animations no longer
dirty the whole screen each frame); startup hydration runs the theme +
onboarding loads concurrently (one storage round-trip before the first
frame); Sentry enables performance/startup traces at 20% sampling when the
DSN define is present (cold-start budget documented in RELEASE.md §2);
`prefer_const_constructors` + `prefer_const_literals_to_create_immutables`
enabled in analysis_options and all 27 hits fixed (`dart fix`), keeping the
analyzer at 0 errors / 0 warnings / 0 new infos. Lists were audited first:
timeline (`ListView.separated`) and journal (`SliverChildBuilderDelegate`)
are already builder-based, and all eight `CustomPainter`s implement
`shouldRepaint`. ✅ Localization started (EN-first): Flutter l10n wired —
`l10n.yaml` + `lib/l10n/app_en.arb` (generated files gitignored, regenerated
on `pub get`/`build`/`test`), `intl` bumped to ^0.20.3 for
`flutter_localizations`, `MaterialApp` delegates wired in `main.dart`, and a
`context.l10n` extension (`lib/l10n/context.dart`) as the single nullable-`of`
handler. Wave 1 extracted — onboarding, home, journal, Settings, reminder
sheet/body — 88 arb keys incl. ICU plurals (`dailyGoalSummary`) and `{time}`
placeholders for localized `TimeOfDay` strings; output is string-identical,
suite stayed 194 green (three `coping_test.dart` pumps that bypass
`MoodiaryApp` now register the delegate themselves). Deliberately deferred:
crisis + legal copy and model enum labels (Mood/Trigger/CopingTool/
Achievement) until the ES/DE/HI translation-policy decision lands — safety
copy and context-free labels need human review, and the clipboard export
shares the mood labels. ✅ Waves 2–4 extracted (2026-12-28): every
remaining screen and widget — logging/edit/export/goal/restore dialogs,
timeline, picker, today + goal cards, nudge/coping banners, filter bar,
week strip, forecast card, and all eight stats cards (recap, streak,
heatmap, highlights, accuracy, trend, recovery, triggers), plus the
weekly-report, thought-record, breathing, grounding, and coping-library
screens. 255 arb keys total; output string-identical throughout (tests
are the gate — two real catches: straight-vs-curly apostrophes in
`doesn't`/`Couldn't`, and gen-l10n leaving bare `#` literal in plural
branches, fixed by using explicit `{count}` references). Three test
files that pump screens directly (bypassing `MoodiaryApp`) now register
the l10n delegate. ✅ Phase-6 localization exit criterion is now
lint-enforced: `test/l10n_guard_test.dart` scans `lib/` for literals in
`Text(...)`/tooltip/label/title/subtitle/hint parameters and fails on
anything not allowlisted; the allowlist is six reasoned entries (main.dart
window title, `lib/models/` enum + achievement titles, crisis/legal
screens, reminder-service notification copy, forecast-provider label) and
is documented shrink-only. ⏳ Remaining: ES/DE/HI arb files (blocked on
the translation-policy decision), wave-3 design groups (model labels,
provider-generated insight sentences, share/export text, OS notification
copy — all currently English-by-design in the allowlist), beta/release
channels (store consoles). Suite: 195 tests green.

---

## Cross-cutting quality bar (every phase)

1. **Tests are the gate:** every phase adds widget/unit tests for new behavior; the suite (113 today) must stay green and grow; analyzer stays at 0 errors / 0 warnings.
2. **Local-first invariant:** the free, offline, no-account experience is never degraded by cloud/premium work.
3. **Safety invariant:** crisis resources and the "not medical advice" framing are never gated, never A/B-tested, never removed.
4. **Privacy invariant:** health/AI/sync data flows are explicit opt-ins with plain-language explanations; no PII in analytics.
5. **Update this file** as phases land: move items to a "Shipped" section with dates, so the roadmap stays truthful.

## Risk register (top 5)

| Risk | Mitigation |
|---|---|
| App-store review friction for mental-health content | Phase 1 compliance first; conservative store descriptions; crisis resources prominent; no diagnostic claims anywhere |
| Sync complexity eats the schedule | Repository layer ships with local-only parity; sync can lag one minor version without blocking Phase 3 |
| AI cost/guardrail blowups | Flag-gated, per-user cost caps, redaction, crisis-escalation tests before any rollout |
| Subscription churn | Yearly-first pricing, streak-freeze + widgets for habit formation, graceful downgrade (data stays) |
| Solo-dev burnout / scope creep | Each phase has hard exit criteria; anything not in a phase waits for the next planning pass |

## Suggested immediate next steps

1. Commit the pending backup/restore work (6 files, suite green at 113).
2. Phase 1 quick wins in order: CI pipeline → crisis resources → privacy policy + declarations → accessibility pass.
3. While Phase 1 lands, prototype the Phase 2 repository interface against the existing providers (no behavior change) to de-risk the big refactor.