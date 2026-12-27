import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../l10n/context.dart';
import '../models/mood.dart';
import '../models/mood_exporter.dart';
import '../models/trigger.dart';
import '../services/share_service.dart';
import '../state/mood_entries_provider.dart';
import '../widgets/app_card.dart';

/// A polished, shareable summary of the last seven days.
///
/// Reached from the Journal's Stats tab ("View weekly report").
class WeeklyReportScreen extends ConsumerWidget {
  const WeeklyReportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(moodEntriesProvider);

    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day - 6);
    final recent = [
      for (final entry in entries)
        if (_isSameDay(entry.loggedAt, start) || entry.loggedAt.isAfter(start))
          entry,
    ];

    final byMood = <Mood, int>{};
    final byTrigger = <Trigger, int>{};
    final byDay = <String, int>{};
    var valenceSum = 0.0;
    for (final entry in recent) {
      byMood.update(entry.mood, (v) => v + 1, ifAbsent: () => 1);
      for (final trigger in entry.triggers) {
        byTrigger.update(trigger, (v) => v + 1, ifAbsent: () => 1);
      }
      final dayKey =
          DateFormat('EEE, MMM d').format(entry.loggedAt);
      byDay.update(dayKey, (v) => v + 1, ifAbsent: () => 1);
      valenceSum += 4 - entry.mood.index;
    }
    final avg = recent.isEmpty ? 0.0 : valenceSum / recent.length;
    final maxMood = byMood.values.fold(0, (a, b) => a > b ? a : b);
    final topTriggers = byTrigger.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topDay = byDay.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.yourWeek),
        actions: [
          IconButton(
            tooltip: context.l10n.shareThisWeek,
            icon: const Icon(Icons.share_outlined),
            onPressed: recent.isEmpty
                ? null
                : () async {
                    HapticFeedback.mediumImpact();
                    await ShareService.share(
                      MoodExporter.weeklySummary(entries, days: 7),
                      title: context.l10n.weekShareTitle,
                    );
                  },
          ),
        ],
      ),
      body: recent.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.event_note, size: 48, color: context.onSurfaceFaint),
                    const SizedBox(height: 16),
                    Text(
                      context.l10n.reportEmptyTitle,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(color: context.onSurfaceMuted),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.l10n.reportEmptyBody,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: context.onSurfaceFaint),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _HeaderCard(
                  rangeStart: start,
                  rangeEnd: now,
                  count: recent.length,
                  overall: MoodExporter.overallDescriptor(avg),
                ),
                const SizedBox(height: 16),
                _DistributionCard(
                    byMood: byMood, maxCount: maxMood),
                if (topTriggers.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _TriggersCard(triggers: topTriggers.take(3).toList()),
                ],
                const SizedBox(height: 16),
                _TopDayCard(
                  day: topDay.first.key,
                  count: topDay.first.value,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFE6A817),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  icon: const Icon(Icons.ios_share),
                  onPressed: () async {
                    HapticFeedback.mediumImpact();
                    await ShareService.share(
                      MoodExporter.weeklySummary(entries, days: 7),
                      title: context.l10n.weekShareTitle,
                    );
                  },
                  label: Text(context.l10n.shareThisWeek,
                      style: const TextStyle(fontSize: 16)),
                ),
              ],
            ),
    );
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.rangeStart,
    required this.rangeEnd,
    required this.count,
    required this.overall,
  });

  final DateTime rangeStart;
  final DateTime rangeEnd;
  final int count;
  final String overall;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(context.l10n.thisWeek, style: context.cardTitle),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: context.faintTint,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  overall,
                  style: Theme.of(context)
                      .textTheme
                      .labelLarge
                      ?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: context.onSurface),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '${DateFormat('MMM d').format(rangeStart)} – '
            '${DateFormat('MMM d').format(rangeEnd)}',
            style:
                Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: context.onSurfaceMuted),
          ),
          const SizedBox(height: 4),
          Text(
            context.l10n.moodsLogged(count),
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _DistributionCard extends StatelessWidget {
  const _DistributionCard({required this.byMood, required this.maxCount});

  final Map<Mood, int> byMood;
  final int maxCount;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.l10n.moodMix, style: context.cardTitle),
          const SizedBox(height: 16),
          for (final mood in Mood.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: Text(mood.label,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: context.onSurface)),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: maxCount == 0
                            ? 0
                            : (byMood[mood] ?? 0) / maxCount,
                        minHeight: 8,
                        backgroundColor: context.faintTint,
                        valueColor: AlwaysStoppedAnimation(mood.color),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 32,
                    child: Text(
                      '${byMood[mood] ?? 0}',
                      textAlign: TextAlign.right,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _TriggersCard extends StatelessWidget {
  const _TriggersCard({required this.triggers});

  final List<MapEntry<Trigger, int>> triggers;

  @override
  Widget build(BuildContext context) {
    final max = triggers.first.value;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.l10n.topTriggers, style: context.cardTitle),
          const SizedBox(height: 16),
          for (final entry in triggers)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Icon(entry.key.icon, size: 18, color: entry.key.color),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 90,
                    child: Text(entry.key.label,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: context.onSurface)),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: entry.value / max,
                        minHeight: 8,
                        backgroundColor: context.faintTint,
                        valueColor:
                            AlwaysStoppedAnimation(entry.key.color),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 32,
                    child: Text(
                      '${entry.value}',
                      textAlign: TextAlign.right,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _TopDayCard extends StatelessWidget {
  const _TopDayCard({required this.day, required this.count});

  final String day;
  final int count;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          const Icon(Icons.today, color: Color(0xFFE6A817)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.l10n.mostActiveDay,
                    style: context.cardTitle),
                const SizedBox(height: 4),
                Text(
                  context.l10n.activeDayCount(day, count),
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: context.onSurfaceMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
