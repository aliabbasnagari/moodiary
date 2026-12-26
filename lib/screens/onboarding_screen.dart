import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories_provider.dart';
import '../l10n/context.dart';
import '../models/goal.dart';
import '../models/mood.dart';
import '../models/trigger.dart';
import '../state/goals_provider.dart';
import '../state/reminder_provider.dart';
import '../state/theme_mode_provider.dart';
import '../widgets/app_card.dart';
import '../widgets/mood_face.dart';
import 'legal_screens.dart';

/// A short, friendly first-run flow shown until the user taps "Get started".
///
/// The parent ([MoodiaryApp]) decides whether to show this or the home
/// screen based on [onboardingCompletedProvider]; completing this calls
/// [onDone] to flip that flag.
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: SafeArea(
        child: _OnboardingBody(onDone: onDone),
      ),
    );
  }
}

class _OnboardingBody extends ConsumerStatefulWidget {
  const _OnboardingBody({required this.onDone});

  final VoidCallback onDone;

  @override
  ConsumerState<_OnboardingBody> createState() => _OnboardingBodyState();
}

class _OnboardingBodyState extends ConsumerState<_OnboardingBody>
    with SingleTickerProviderStateMixin {
  late final PageController _controller;
  int _page = 0;
  bool _remindersOn = false;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _advance() {
    if (_page < 3) {
      _controller.nextPage(duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut);
    }
  }

  void _finish() {
    HapticFeedback.mediumImpact();
    if (_remindersOn) {
      // Best-effort opt-in: enable once persisted settings are loaded so
      // the load can't clobber it. Unsupported devices and denied
      // permissions stay silent — Settings can retry.
      final notifier = ref.read(reminderProvider.notifier);
      notifier.whenLoaded.then((_) => notifier.setEnabled(true));
    }
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 24),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _finish,
            child:
                Text(context.l10n.skip, style: TextStyle(color: context.onSurfaceFaint)),
          ),
        ),
        Expanded(
          child: PageView(
            controller: _controller,
            onPageChanged: (p) => setState(() => _page = p),
            children: [
              _Page(
                faces: true,
                title: context.l10n.trackHowYouFeel,
                body: context.l10n.trackBody,
              ),
              _Page(
                triggers: true,
                title: context.l10n.addTheContext,
                body: context.l10n.contextBody,
              ),
              _Page(
                report: true,
                title: context.l10n.seeYourPatterns,
                body: context.l10n.patternsBody,
              ),
              _PersonalizePage(
                remindersOn: _remindersOn,
                onRemindersChanged: (v) =>
                    setState(() => _remindersOn = v),
              ),
            ],
          ),
        ),
        // Dots.
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(4, (i) => AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: i == _page ? 22 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: i == _page
                        ? const Color(0xFFE6A817)
                        : context.hairline,
                    borderRadius: BorderRadius.circular(4),
                  ),
                )),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: _page < 3
              ? SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFE6A817),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    onPressed: _advance,
                    child: Text(context.l10n.next,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                )
              : SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFE6A817),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    onPressed: _finish,
                    child: Text(context.l10n.startMyDiary,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: Column(
            children: [
              Text(
                context.l10n.onboardingDisclaimer,
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(color: context.onSurfaceFaint),
              ),
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const PrivacyPolicyScreen(),
                      ),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: context.onSurfaceMuted,
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(context.l10n.privacyPolicy,
                        style: const TextStyle(fontSize: 12)),
                  ),
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const TermsOfServiceScreen(),
                      ),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: context.onSurfaceMuted,
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(context.l10n.termsOfService,
                        style: const TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({this.faces, this.triggers, this.report, required this.title,
      required this.body});

  final bool? faces;
  final bool? triggers;
  final bool? report;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _hero(context),
        const SizedBox(height: 32),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            title,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700, color: context.onSurface),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Text(
            body,
            style: Theme.of(context)
                .textTheme
                .bodyLarge
                ?.copyWith(color: context.onSurfaceMuted, height: 1.4),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }

  Widget _hero(BuildContext context) {
    if (faces == true) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final mood in Mood.values)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: MoodFace(mood: mood, size: 44),
            ),
        ],
      );
    }
    if (triggers == true) {
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final trigger in Trigger.values.take(5))
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: trigger.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(trigger.icon, size: 16, color: trigger.color),
                  const SizedBox(width: 6),
                  Text(trigger.label, style: context.cardTitle.copyWith(fontSize: 13)),
                ],
              ),
            ),
        ],
      );
    }
    // report
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.hairline),
      ),
      child: Column(
        children: [
          Row(
            children: [
              for (final mood in Mood.values.take(3)) ...[
                Expanded(
                  child: Column(
                    children: [
                      Container(
                        height: 28,
                        decoration: BoxDecoration(
                          color: mood.color,
                          borderRadius:
                              const BorderRadius.vertical(top: Radius.circular(6)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Text(context.l10n.moodTrendLast7Days,
              style: context.cardTitle.copyWith(fontSize: 13)),
        ],
      ),
    );
  }
}

/// The tailoring step (PHASES.md Phase 5): goal focus, reminder opt-in,
/// theme pick. Goal and theme apply the moment they're tapped (both are
/// changeable later in Settings); the reminder opt-in is applied on
/// "Start my diary" so the OS permission prompt lands at a decided moment.
class _PersonalizePage extends ConsumerWidget {
  const _PersonalizePage({
    required this.remindersOn,
    required this.onRemindersChanged,
  });

  final bool remindersOn;
  final ValueChanged<bool> onRemindersChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goal = ref.watch(goalsProvider);
    final themeMode = ref.watch(themeModeProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 4),
          Text(
            context.l10n.makeItYours,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700, color: context.onSurface),
          ),
          const SizedBox(height: 4),
          Text(
            context.l10n.personalizeSubtitle,
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: context.onSurfaceMuted),
          ),
          const SizedBox(height: 16),
          _QuestionLabel(context.l10n.howOftenCheckIn),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(context.l10n.daily),
                selected: goal.type == GoalType.daily,
                onSelected: (_) => ref
                    .read(goalsProvider.notifier)
                    .set(const Goal(type: GoalType.daily)),
              ),
              ChoiceChip(
                label: Text(context.l10n.aFewTimesAWeek),
                selected: goal.type == GoalType.weekly,
                onSelected: (_) => ref
                    .read(goalsProvider.notifier)
                    .set(const Goal(type: GoalType.weekly)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _QuestionLabel(context.l10n.gentleNudge),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            value: remindersOn,
            title: Text(context.l10n.dailyReminderAtEightPm),
            onChanged: onRemindersChanged,
          ),
          const SizedBox(height: 12),
          _QuestionLabel(context.l10n.theme),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final (mode, label) in [
                (ThemeMode.light, context.l10n.themeLight),
                (ThemeMode.dark, context.l10n.themeDark),
                (ThemeMode.system, context.l10n.themeSystem),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: themeMode == mode,
                  onSelected: (_) => _applyTheme(ref, mode),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  static void _applyTheme(WidgetRef ref, ThemeMode mode) {
    ref.read(themeModeProvider.notifier).state = mode;
    ref.read(appSettingsRepositoryProvider).saveThemeMode(mode);
  }
}

class _QuestionLabel extends StatelessWidget {
  const _QuestionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: context.onSurface,
          ),
    );
  }
}
