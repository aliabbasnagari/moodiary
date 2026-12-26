import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../data/repositories_provider.dart';
import '../l10n/context.dart';
import '../state/reminder_provider.dart';
import '../state/theme_mode_provider.dart';
import '../widgets/app_card.dart';
import '../widgets/coping_support_banner.dart';
import '../widgets/export_dialog.dart';
import '../widgets/reveal.dart';
import '../widgets/forecast_accuracy_card.dart';
import '../widgets/goal_progress_card.dart';
import '../widgets/mood_forecast_card.dart';
import '../widgets/mood_nudge_banner.dart';
import '../widgets/mood_picker.dart';
import '../widgets/mood_timeline.dart';
import '../widgets/reminder_sheet.dart';
import '../widgets/responsive.dart';
import '../widgets/today_card.dart';
import '../widgets/week_mood_strip.dart';
import 'crisis_support_screen.dart';
import 'mood_journal_screen.dart';
import 'settings_screen.dart';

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
        title: Text(
          context.l10n.appName,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: context.l10n.dailyReminder,
            icon: Icon(
              reminderEnabled
                  ? Icons.notifications_active
                  : Icons.notifications_none,
            ),
            onPressed: () => _showReminderSheet(context),
          ),
          IconButton(
            tooltip: context.l10n.export,
            icon: const Icon(Icons.share_outlined),
            onPressed: () => showExportDialog(context, ref),
          ),
          IconButton(
            tooltip: context.l10n.toggleDarkMode,
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              final next = isDark ? ThemeMode.light : ThemeMode.dark;
              ref.read(themeModeProvider.notifier).state = next;
              ref.read(appSettingsRepositoryProvider).saveThemeMode(next);
            },
          ),
          IconButton(
            tooltip: context.l10n.settings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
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
          tabs: [
            Tab(text: context.l10n.tabLog),
            Tab(text: context.l10n.tabTimeline),
            Tab(text: context.l10n.tabJournal),
          ],
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => Column(
            children: [
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: dashboardMaxWidth(constraints.maxWidth),
                    ),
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
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: TextButton(
                  onPressed: () => Navigator.push<void>(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const CrisisSupportScreen(),
                    ),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: context.onSurfaceMuted,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Text(
                    context.l10n.needHelpNow,
                    style: const TextStyle(
                      fontSize: 12,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
            ],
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
        ? context.l10n.goodMorning
        : hour < 17
            ? context.l10n.goodAfternoon
            : context.l10n.goodEvening;
    return '$word · ${DateFormat('EEE, MMM d').format(now)}';
  }

  Widget _buildLogTab() {
    // A vertical text flow: stays a reading column even inside the wide
    // dashboard body on large windows.
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: kReadingColumn),
        child: SingleChildScrollView(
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
          const Reveal(index: 3, child: CopingSupportBanner()),
          Reveal(
            index: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.howAreYouFeeling,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  context.l10n.tapAFaceToLogIt,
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
          const Reveal(index: 5, child: GoalProgressCard()),
          const Reveal(index: 6, child: MoodForecastCard()),
          const Reveal(index: 7, child: ForecastAccuracyCard()),
          const SizedBox(height: 16),
          Reveal(
            index: 8,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.recentMoods,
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
      ),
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
          MoodTimeline(
            emptyHint: context.l10n.timelineEmptyHint,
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

}
