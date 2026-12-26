import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../l10n/context.dart';
import '../models/mood.dart';
import '../state/journal_filter_provider.dart';
import '../state/mood_entries_provider.dart';
import '../widgets/app_card.dart';
import '../widgets/highlights_card.dart';
import '../widgets/journal_filter_bar.dart';
import '../widgets/mood_calendar_heatmap.dart';
import '../widgets/mood_entry_edit_dialog.dart';
import '../widgets/mood_face.dart';
import '../widgets/mood_recovery_card.dart';
import '../widgets/mood_trend_chart.dart';
import '../widgets/responsive.dart';
import '../widgets/streak_achievements_card.dart';
import '../widgets/trigger_insights_card.dart';
import 'weekly_report_screen.dart';
import '../widgets/weekly_recap_card.dart';

class MoodJournalScreen extends ConsumerStatefulWidget {
  const MoodJournalScreen({super.key});

  @override
  ConsumerState<MoodJournalScreen> createState() => _MoodJournalScreenState();
}

class _MoodJournalScreenState extends ConsumerState<MoodJournalScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController =
      TabController(length: 2, vsync: this);

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final allEntries = ref.watch(moodEntriesProvider);
    final filter = ref.watch(journalFilterProvider);

    if (allEntries.isEmpty) {
      return Center(
        child: Text(
          context.l10n.noMoodsLoggedYet,
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: context.onSurfaceMuted),
        ),
      );
    }

    final entries =
        allEntries.where(filter.matches).toList(growable: false);

    return Column(
      children: [
         TabBar(
           controller: _tabController,
           labelColor: context.onSurface,
           unselectedLabelColor: context.onSurfaceFaint,
           indicatorColor: const Color(0xFFE6A817),
          indicatorWeight: 3,
          indicatorSize: TabBarIndicatorSize.label,
          labelStyle: const TextStyle(fontWeight: FontWeight.w600),
          tabs: [
            Tab(text: context.l10n.tabEntries),
            Tab(text: context.l10n.tabStats),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildEntriesTab(entries),
              const _StatsTab(),
            ],
          ),
        ),
      ],
    );
  }

  /// Pure entry browsing — filter bar plus the entries grouped by day.
  ///
  /// A vertical reading list: stays a reading column even inside the wide
  /// dashboard body on large windows.
  Widget _buildEntriesTab(List<MoodEntry> entries) {
    if (entries.isEmpty) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: kReadingColumn),
          child: Column(
            children: [
              const SizedBox(height: 16),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: JournalFilterBar(),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.filter_alt_off,
                          size: 36, color: context.onSurfaceFaint),
                      const SizedBox(height: 8),
                      Text(
                        context.l10n.noEntriesMatchFilters,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: context.onSurfaceMuted),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final groupedEntries = <String, List<MoodEntry>>{};
    for (final entry in entries) {
      final dayKey = DateFormat('yyyy-MM-dd').format(entry.loggedAt);
      groupedEntries.update(
        dayKey,
        (value) => value..add(entry),
        ifAbsent: () => [entry],
      );
    }

    final sortedDays = groupedEntries.keys.toList()
      ..sort((a, b) => b.compareTo(a));

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: kReadingColumn),
        child: CustomScrollView(
          slivers: [
            // Filter bar pinned at the very top.
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: JournalFilterBar(),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    final dayKey = sortedDays[i];
                    final dayEntries = groupedEntries[dayKey]!;
                    final date = DateFormat(
                      'EEEE, MMMM d, yyyy',
                    ).format(dayEntries[0].loggedAt);

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8, left: 4),
                          child: Text(
                            date,
                            style: Theme.of(
                              context,
                            ).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600),
                          ),
                        ),
                        for (final entry in dayEntries)
                          _JournalEntryCard(entry: entry),
                      ],
                    );
                  },
                  childCount: sortedDays.length,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The analytics view: trend chart plus the insight cards.
///
/// A dashboard: one column of cards on phone-width content, two columns
/// once the content is wide enough (large windows, tablets, foldables).
class _StatsTab extends ConsumerWidget {
  const _StatsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const gap = 16.0;
          final twoColumn = constraints.maxWidth >= kTwoColumnMinWidth;
          final cards = <Widget>[
            const MoodTrendChart(),
            const MoodCalendarHeatmap(),
            const WeeklyRecapCard(),
            const TriggerInsightsCard(),
            const MoodRecoveryCard(),
            const StreakAchievementsCard(),
            const HighlightsCard(),
          ];
          return Column(
            children: [
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  icon: const Icon(Icons.insights_outlined),
                  label: Text(context.l10n.viewWeeklyReport),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const WeeklyReportScreen(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (twoColumn)
                Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final card in cards)
                      SizedBox(
                        width: (constraints.maxWidth - gap) / 2,
                        child: card,
                      ),
                  ],
                )
              else
                Column(
                  children: [
                    for (var i = 0; i < cards.length; i++) ...[
                      if (i > 0) const SizedBox(height: 16),
                      cards[i],
                    ],
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}

class _JournalEntryCard extends ConsumerWidget {
  final MoodEntry entry;

  const _JournalEntryCard({required this.entry});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
       decoration: BoxDecoration(
         color: context.cardSurface,
         gradient: LinearGradient(
           begin: Alignment.topLeft,
           end: Alignment.bottomRight,
           colors: [
             entry.mood.color.withValues(alpha: 0.1),
             entry.mood.color.withValues(alpha: 0.1),
           ],
         ),
         borderRadius: BorderRadius.circular(12),
         border: Border.all(color: entry.mood.color, width: 2),
       ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MoodFace(mood: entry.mood, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.mood.label,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
                if (entry.note != null && entry.note!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    entry.note!,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
                const SizedBox(height: 4),
                 Text(
                   DateFormat.jm().format(entry.loggedAt),
                   style: Theme.of(context)
                       .textTheme
                       .bodySmall
                       ?.copyWith(color: context.onSurfaceMuted),
                 ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _CardActionButton(
                icon: Icons.copy,
                tooltip: context.l10n.copyEntry,
                onTap: () => _copyEntry(context),
              ),
              const SizedBox(height: 8),
              _CardActionButton(
                icon: Icons.edit_outlined,
                tooltip: context.l10n.editEntry,
                onTap: () {
                  showDialog<void>(
                    context: context,
                    builder: (context) => MoodEntryEditDialog(entry: entry),
                  );
                },
              ),
              const SizedBox(height: 8),
              _CardActionButton(
                icon: Icons.delete_outline,
                tooltip: context.l10n.deleteEntry,
                onTap: () => _confirmDelete(context, ref),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _copyEntry(BuildContext context) {
    final note = entry.note?.trim() ?? '';
    final reflection = entry.promptResponse?.trim() ?? '';
    final parts = <String>[
      '${entry.mood.label} — '
      '${DateFormat('EEE, MMM d, yyyy · h:mm a').format(entry.loggedAt)}',
      if (note.isNotEmpty) note,
      if (reflection.isNotEmpty) 'Reflection: $reflection',
    ];
    Clipboard.setData(ClipboardData(text: parts.join('\n')));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(context.l10n.entryCopiedToClipboard),
        duration: const Duration(seconds: 2),
      ));
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.deleteEntryTitle),
        content: Text(context.l10n.deleteEntryBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      HapticFeedback.mediumImpact();
      final removed = entry;
      final notifier = ref.read(moodEntriesProvider.notifier);
      notifier.removeEntry(removed.id);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(context.l10n.entryDeleted),
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: context.l10n.undo,
            onPressed: () {
              HapticFeedback.selectionClick();
              notifier.addEntry(removed);
            },
          ),
        ));
    }
  }
}

class _CardActionButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _CardActionButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Icon(icon, size: 18, color: context.onSurfaceMuted),
      ),
    );
  }
}
