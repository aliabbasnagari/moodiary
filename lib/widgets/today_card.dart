import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../models/mood.dart';
import '../state/mood_entries_provider.dart';
import 'app_card.dart';
import 'mood_face.dart';

/// The focal card for the Log tab: what the user logged today (or a gentle
/// reminder that nothing is logged yet).
class TodayCard extends ConsumerWidget {
  const TodayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(moodEntriesProvider);
    final now = DateTime.now();

    final todays = [
      for (final entry in entries)
        if (_isSameDay(entry.loggedAt, now)) entry,
    ]..sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
    final latest = todays.isEmpty ? null : todays.first;

    return AppCard(
      margin: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Today', style: context.cardTitle),
              const Spacer(),
              if (todays.length > 1)
                Text(
                  '${todays.length} logged',
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(color: context.onSurfaceFaint),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (latest == null)
            Row(
              children: [
                Icon(Icons.schedule, size: 20, color: context.onSurfaceMuted),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Not logged yet — tap a face below.',
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: context.onSurfaceMuted),
                  ),
                ),
              ],
            )
          else ...[
            Row(
              children: [
                MoodFace(mood: latest.mood, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        latest.mood.label,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Logged at ${DateFormat.jm().format(latest.loggedAt)}',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: context.onSurfaceFaint,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (latest.note != null && latest.note!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: context.faintTint,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  latest.note!,
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
