import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/goal.dart';
import '../state/app_prefs.dart';
import '../state/goals_provider.dart';
import '../state/theme_mode_provider.dart';
import '../widgets/app_card.dart';
import '../widgets/export_dialog.dart';
import '../widgets/goal_settings_dialog.dart';
import '../widgets/reminder_settings_body.dart';
import '../widgets/restore_dialog.dart';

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
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: SingleChildScrollView(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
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
                            AppPrefs.saveThemeMode(next);
                          },
                        ),
                      ),
                    ),
                    _Section(
                      title: 'Daily reminder',
                      child: AppCard(child: const ReminderSettingsBody()),
                    ),
                    _Section(
                      title: 'Logging goal',
                      child: AppCard(
                        padding:
                            const EdgeInsets.symmetric(horizontal: 16),
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            Icons.flag_outlined,
                            color: context.onSurfaceMuted,
                          ),
                          title: Text(
                            'Current goal',
                            style: TextStyle(color: context.onSurface),
                          ),
                          subtitle: Text(
                            goalSummary,
                            style: TextStyle(color: context.onSurfaceMuted),
                          ),
                          trailing: Icon(
                            Icons.chevron_right,
                            size: 20,
                            color: context.onSurfaceFaint,
                          ),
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
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                Icons.ios_share,
                                color: context.onSurfaceMuted,
                              ),
                              title: Text(
                                'Export your diary',
                                style: TextStyle(color: context.onSurface),
                              ),
                              subtitle: Text(
                                'Share as readable text, CSV, or a JSON backup.',
                                style: TextStyle(color: context.onSurfaceMuted),
                              ),
                              trailing: Icon(
                                Icons.chevron_right,
                                size: 20,
                                color: context.onSurfaceFaint,
                              ),
                              onTap: () => showExportDialog(context, ref),
                            ),
                            Divider(
                              height: 1,
                              thickness: 1,
                              color: context.hairline,
                            ),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                Icons.settings_backup_restore,
                                color: context.onSurfaceMuted,
                              ),
                              title: Text(
                                'Restore from backup',
                                style: TextStyle(color: context.onSurface),
                              ),
                              subtitle: Text(
                                'Paste a backup JSON to bring your entries back.',
                                style: TextStyle(color: context.onSurfaceMuted),
                              ),
                              trailing: Icon(
                                Icons.chevron_right,
                                size: 20,
                                color: context.onSurfaceFaint,
                              ),
                              onTap: () => showRestoreDialog(context, ref),
                            ),
                          ],
                        ),
                      ),
                    ),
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