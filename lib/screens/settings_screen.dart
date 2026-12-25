import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories_provider.dart';
import '../models/goal.dart';
import '../state/goals_provider.dart';
import '../state/theme_mode_provider.dart';
import '../widgets/app_card.dart';
import '../widgets/export_dialog.dart';
import '../widgets/goal_settings_dialog.dart';
import '../widgets/reminder_settings_body.dart';
import '../widgets/responsive.dart';
import '../widgets/restore_dialog.dart';
import 'crisis_support_screen.dart';
import 'legal_screens.dart';

/// The central hub for app preferences: appearance, the daily reminder,
/// the logging goal, and data export.
///
/// Reached from the gear icon in the home app bar. The individual controls
/// are shared with their original homes (the reminder bell sheet, the goal
/// progress card, the export button), so there is one implementation of
/// each behaviour.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final isDark = themeMode == ThemeMode.dark;
    final goal = ref.watch(goalsProvider);
    final goalSummary = goal.type == GoalType.daily
        ? 'Daily · ${goal.dailyTarget} check-in${goal.dailyTarget == 1 ? '' : 's'} per day'
        : 'Weekly · ${goal.weeklyTarget} check-ins per week';

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Settings',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final sections = <Widget>[
              _Section(
                title: 'Appearance',
                child: AppCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: isDark,
                    title: Text(
                      'Dark mode',
                      style: TextStyle(color: context.onSurface),
                    ),
                    subtitle: Text(
                      'A warm charcoal palette for low light.',
                      style: TextStyle(color: context.onSurfaceMuted),
                    ),
                    onChanged: (value) {
                      HapticFeedback.selectionClick();
                      final next =
                          value ? ThemeMode.dark : ThemeMode.light;
                      ref.read(themeModeProvider.notifier).state = next;
                      ref
                          .read(appSettingsRepositoryProvider)
                          .saveThemeMode(next);
                    },
                  ),
                ),
              ),
              const _Section(
                title: 'Daily reminder',
                child: AppCard(child: ReminderSettingsBody()),
              ),
              _Section(
                title: 'Logging goal',
                child: AppCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16),
                  child: _NavTile(
                    icon: Icons.flag_outlined,
                    title: 'Current goal',
                    subtitle: goalSummary,
                    onTap: () => showGoalSettingsDialog(context, ref),
                  ),
                ),
              ),
              _Section(
                title: 'Your data',
                child: AppCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      _NavTile(
                        icon: Icons.ios_share,
                        title: 'Export your diary',
                        subtitle:
                            'Share as readable text, CSV, or a JSON backup.',
                        onTap: () => showExportDialog(context, ref),
                      ),
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: context.hairline,
                      ),
                      _NavTile(
                        icon: Icons.settings_backup_restore,
                        title: 'Restore from backup',
                        subtitle:
                            'Paste a backup JSON to bring your entries back.',
                        onTap: () => showRestoreDialog(context, ref),
                      ),
                    ],
                  ),
                ),
              ),
              _Section(
                title: 'Support & legal',
                child: AppCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      _NavTile(
                        icon: Icons.support,
                        title: 'Crisis & support resources',
                        subtitle:
                            'Helplines and immediate help — available 24/7.',
                        onTap: () =>
                            _push(context, const CrisisSupportScreen()),
                      ),
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: context.hairline,
                      ),
                      _NavTile(
                        icon: Icons.privacy_tip_outlined,
                        title: 'Privacy policy',
                        subtitle: 'How Moodiary handles your data.',
                        onTap: () =>
                            _push(context, const PrivacyPolicyScreen()),
                      ),
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: context.hairline,
                      ),
                      _NavTile(
                        icon: Icons.gavel_outlined,
                        title: 'Terms of service',
                        subtitle: 'The agreement for using Moodiary.',
                        onTap: () =>
                            _push(context, const TermsOfServiceScreen()),
                      ),
                    ],
                  ),
                ),
              ),
            ];

            final contentWidth = dashboardContentWidth(constraints.maxWidth);
            final twoColumn = contentWidth >= kTwoColumnMinWidth;

            return Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: dashboardMaxWidth(constraints.maxWidth),
                ),
                child: SingleChildScrollView(
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (twoColumn)
                          Wrap(
                            spacing: 16,
                            children: [
                              for (final section in sections)
                                SizedBox(
                                  width: (contentWidth - 16) / 2,
                                  child: section,
                                ),
                            ],
                          )
                        else
                          ...sections,
                        const SizedBox(height: 8),
                        Center(
                          child: Text(
                            'Moodiary · your entries stay on this device',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(color: context.onSurfaceFaint),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A titled settings group: heading plus one card.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        child,
        const SizedBox(height: 20),
      ],
    );
  }
}

/// A settings row that navigates somewhere: icon, title, subtitle, chevron.
class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: context.onSurfaceMuted),
      title: Text(title, style: TextStyle(color: context.onSurface)),
      subtitle: Text(subtitle, style: TextStyle(color: context.onSurfaceMuted)),
      trailing: Icon(
        Icons.chevron_right,
        size: 20,
        color: context.onSurfaceFaint,
      ),
      onTap: onTap,
    );
  }
}

void _push(BuildContext context, Widget page) {
  Navigator.push<void>(
    context,
    MaterialPageRoute<void>(builder: (_) => page),
  );
}