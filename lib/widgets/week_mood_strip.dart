import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import '../l10n/context.dart';
import '../models/mood.dart';
import '../state/mood_entries_provider.dart';
import 'app_card.dart';

/// A horizontal strip of the last 7 days, colored by the moods logged on
/// each day. Days with several moods show one band per mood (oldest on the
/// left). Today's cell gets a gold ring.
class WeekMoodStrip extends ConsumerWidget {
  const WeekMoodStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(moodEntriesProvider);

    final today = DateTime.now();
    final days = <DateTime>[
      for (int i = 6; i >= 0; i--)
        DateTime(today.year, today.month, today.day - i),
    ];

    // Day key -> that day's moods, oldest first.
    final byDay = <String, List<MoodEntry>>{};
    for (final entry in entries) {
      final key = _dayKey(entry.loggedAt);
      byDay.putIfAbsent(key, () => []).add(entry);
    }
    final moodsByDay = <String, List<Mood>>{
      for (final day in byDay.entries)
        day.key: _moodsOldestFirst(day.value),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              context.l10n.thisWeek,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const Spacer(),
            Text(
              '${DateFormat('MMM d').format(days.first)} – '
              '${DateFormat('MMM d').format(days.last)}',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: context.onSurfaceFaint),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 6,
          children: [
            for (int i = 0; i < days.length; i++)
              _DayCell(
                day: days[i],
                moods: moodsByDay[_dayKey(days[i])] ?? const [],
                isToday: i == days.length - 1,
              ),
          ],
        ),
      ],
    );
  }

  static String _dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

  /// The day's moods in the order they were logged (oldest first).
  static List<Mood> _moodsOldestFirst(List<MoodEntry> entries) {
    final sorted = [...entries]
      ..sort((a, b) => a.loggedAt.compareTo(b.loggedAt));
    return sorted.map((entry) => entry.mood).toList(growable: false);
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.moods,
    required this.isToday,
  });

  final DateTime day;
  final List<Mood> moods;
  final bool isToday;

  String _tooltip(AppLocalizations l10n) {
    final date = DateFormat('EEE, MMM d').format(day);
    if (moods.isEmpty) return '$date · ${l10n.noMoodLogged}';
    return '$date · ${moods.map((m) => m.label).join(', ')}';
  }

  @override
  Widget build(BuildContext context) {
    final labelStyle = Theme.of(context).textTheme.labelSmall?.copyWith(
          color: isToday ? context.onSurface : context.onSurfaceMuted,
          fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
        );

    return Tooltip(
      message: _tooltip(context.l10n),
      child: Column(
        children: [
          Text(DateFormat('EE').format(day), style: labelStyle),
          const SizedBox(height: 4),
          Container(
            width: 40,
            height: 46,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isToday
                    ? const Color(0xFFE6A817)
                    : context.hairline,
                width: isToday ? 2 : 1,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: moods.isEmpty
                  ? Container(
                      color: context.faintTint,
                    )
                  : Row(
                      children: [
                        for (final mood in moods)
                          Expanded(child: ColoredBox(color: mood.color)),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 4),
          Text('${day.day}', style: labelStyle),
        ],
      ),
    );
  }
}
