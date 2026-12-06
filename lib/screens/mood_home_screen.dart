import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../models/mood_exporter.dart';
import '../services/share_service.dart';
import '../state/app_prefs.dart';
import '../state/mood_entries_provider.dart';
import '../state/reminder_provider.dart';
import '../state/theme_mode_provider.dart';
import '../widgets/app_card.dart';
import '../widgets/reveal.dart';
import '../widgets/forecast_accuracy_card.dart';
import '../widgets/goal_progress_card.dart';
import '../widgets/mood_forecast_card.dart';
import '../widgets/mood_nudge_banner.dart';
import '../widgets/mood_picker.dart';
import '../widgets/mood_timeline.dart';
import '../widgets/reminder_sheet.dart';
import '../widgets/today_card.dart';
import '../widgets/week_mood_strip.dart';
import 'mood_journal_screen.dart';

class MoodHomeScreen extends ConsumerStatefulWidget {
  const MoodHomeScreen({super.key});

  @override
  ConsumerState<MoodHomeScreen> createState() => _MoodHomeScreenState();
}

class _MoodHomeScreenState extends ConsumerState<MoodHomeScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(
    length: 3,
    vsync: this,
  );

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final isDark = themeMode == ThemeMode.dark;
    final reminderEnabled = ref.watch(reminderProvider.select((s) => s.enabled));

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Moodiary',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Daily reminder',
            icon: Icon(
              reminderEnabled
                  ? Icons.notifications_active
                  : Icons.notifications_none,
            ),
            onPressed: () => _showReminderSheet(context),
          ),
          IconButton(
            tooltip: 'Export',
            icon: const Icon(Icons.share_outlined),
            onPressed: () => _showExportDialog(context, ref),
          ),
          IconButton(
            tooltip: 'Toggle dark mode',
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              final next = isDark ? ThemeMode.light : ThemeMode.dark;
              ref.read(themeModeProvider.notifier).state = next;
              AppPrefs.saveThemeMode(next);
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: context.onSurface,
          unselectedLabelColor: context.onSurfaceFaint,
          indicatorColor: const Color(0xFFE6A817),
          indicatorWeight: 3,
          indicatorSize: TabBarIndicatorSize.label,
          labelStyle: const TextStyle(fontWeight: FontWeight.w600),
          tabs: const [
            Tab(text: 'Log'),
            Tab(text: 'Timeline'),
            Tab(text: 'Journal'),
          ],
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildLogTab(),
                  _buildTimelineTab(),
                  const MoodJournalScreen(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// "Good morning" / "Good afternoon" / "Good evening" with the date.
  String get _greeting {
    final now = DateTime.now();
    final hour = now.hour;
    final word = hour < 12
        ? 'Good morning'
        : hour < 17
            ? 'Good afternoon'
            : 'Good evening';
    return '$word · ${DateFormat('EEE, MMM d').format(now)}';
  }

  Widget _buildLogTab() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          Reveal(
            child: Text(
              _greeting,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(
                      color: context.onSurfaceMuted,
                      fontWeight: FontWeight.w500),
            ),
          ),
          const SizedBox(height: 16),
          const Reveal(index: 1, child: TodayCard()),
          const Reveal(index: 2, child: MoodNudgeBanner()),
          Reveal(
            index: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'How are you feeling?',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  'Tap a face to log it.',
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: context.onSurfaceMuted),
                ),
                const SizedBox(height: 24),
                const MoodPicker(),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Reveal(index: 4, child: GoalProgressCard()),
          const Reveal(index: 5, child: MoodForecastCard()),
          const Reveal(index: 6, child: ForecastAccuracyCard()),
          const SizedBox(height: 16),
          Reveal(
            index: 7,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Recent moods',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                const MoodTimeline(),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineTab() {
    return SingleChildScrollView(
      child: Column(
        children: [
          const SizedBox(height: 24),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: WeekMoodStrip(),
          ),
          const SizedBox(height: 12),
          const MoodTimeline(
            emptyHint: 'Log a mood from the Log tab to see it here',
          ),
        ],
      ),
    );
  }

  /// Opens the daily check-in reminder settings sheet.
  void _showReminderSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const ReminderSheet(),
    );
  }

  /// Opens a small dialog offering to share the diary as text or CSV.
  void _showExportDialog(BuildContext context, WidgetRef ref) {
    final entries = ref.read(moodEntriesProvider);
    if (entries.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Log a mood first — nothing to export yet.')),
      );
      return;
    }

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Export your diary'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ExportTile(
                icon: Icons.description_outlined,
                label: 'Share as text',
                subtitle: 'A readable diary you can paste anywhere.',
                onTap: () async {
                  final messenger = ScaffoldMessenger.of(dialogContext);
                  Navigator.pop(dialogContext);
                  HapticFeedback.mediumImpact();
                  final outcome = await ShareService.share(
                    MoodExporter.diary(entries),
                    title: 'Moodiary diary',
                  );
                  _reportExport(messenger, outcome);
                },
              ),
              const SizedBox(height: 8),
              _ExportTile(
                icon: Icons.table_view_outlined,
                label: 'Share as CSV',
                subtitle: 'One row per entry, ready for a spreadsheet.',
                onTap: () async {
                  final messenger = ScaffoldMessenger.of(dialogContext);
                  Navigator.pop(dialogContext);
                  HapticFeedback.mediumImpact();
                  final outcome = await ShareService.share(
                    MoodExporter.csv(entries),
                    title: 'Moodiary CSV',
                  );
                  _reportExport(messenger, outcome);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  void _reportExport(
      ScaffoldMessengerState messenger, ShareOutcome outcome) {
    switch (outcome) {
      case ShareOutcome.shared:
        // The system share sheet took over; no extra feedback needed.
        break;
      case ShareOutcome.copied:
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
              const SnackBar(content: Text('Copied to clipboard')));
        break;
      case ShareOutcome.failed:
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(
              content: Text('Couldn\'t share on this device.')));
        break;
    }
  }
}

/// A single tappable option inside the export dialog.
class _ExportTile extends StatelessWidget {
  const _ExportTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: context.faintTint,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: context.onSurfaceMuted),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: Theme.of(context)
                          .textTheme
                          .bodyLarge
                          ?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: context.onSurface)),
                  Text(subtitle,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: context.onSurfaceMuted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
