import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../l10n/context.dart';
import '../models/mood.dart';
import '../state/mood_calendar_provider.dart';
import 'app_card.dart';
import 'mood_face.dart';

/// A GitHub-style month grid where each day is colored by the mood of the
/// most recent entry logged that day.
///
/// Tapping a day with entries opens a sheet listing them. Future days are
/// inert; today gets a ring.
class MoodCalendarHeatmap extends ConsumerStatefulWidget {
  const MoodCalendarHeatmap({super.key});

  @override
  ConsumerState<MoodCalendarHeatmap> createState() =>
      _MoodCalendarHeatmapState();
}

class _MoodCalendarHeatmapState extends ConsumerState<MoodCalendarHeatmap> {
  static const _weekdays = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
  static const _gap = 6.0;
  static const _maxCell = 52.0;

  DateTime _month =
      DateTime(DateTime.now().year, DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    final byDay = ref.watch(entriesByDayProvider);
    final now = DateTime.now();
    final monthLabel = DateFormat('MMMM yyyy').format(_month);
    final canGoNext = _month.isBefore(DateTime(now.year, now.month));
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    // Sunday-first grid: Monday is weekday 1 … Sunday is 7 → offset 0.
    final leading = DateTime(_month.year, _month.month, 1).weekday % 7;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                context.l10n.moodCalendar,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              IconButton(
                tooltip: context.l10n.previousMonth,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_left),
                onPressed: () => setState(() =>
                    _month = DateTime(_month.year, _month.month - 1, 1)),
              ),
              SizedBox(
                width: 128,
                child: Text(
                  monthLabel,
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: context.l10n.nextMonth,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_right),
                onPressed: canGoNext
                    ? () => setState(() =>
                        _month = DateTime(_month.year, _month.month + 1, 1))
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final cell = ((constraints.maxWidth - 6 * _gap) / 7)
                  .clamp(0.0, _maxCell);
              final cells = <DateTime?>[
                for (int i = 0; i < leading; i++) null,
                for (int day = 1; day <= daysInMonth; day++)
                  DateTime(_month.year, _month.month, day),
              ];
              while (cells.length % 7 != 0) {
                cells.add(null);
              }

              Widget spaced(Widget child, int index) => Padding(
                    padding: EdgeInsets.only(
                        right: index % 7 == 6 ? 0 : _gap),
                    child: child,
                  );

              return Center(
                child: Column(
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (int i = 0; i < 7; i++)
                          spaced(
                            SizedBox(
                              width: cell,
                              child: Center(
                                child: Text(
                                  _weekdays[i],
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                          color: context.onSurfaceFaint),
                                ),
                              ),
                            ),
                            i,
                          ),
                      ],
                    ),
                    const SizedBox(height: _gap),
                    for (int i = 0; i < cells.length; i += 7)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (int j = i; j < i + 7; j++)
                            spaced(
                              cells[j] == null
                                  ? SizedBox(width: cell, height: cell)
                                  : SizedBox(
                                      width: cell,
                                      height: cell,
                                      child: _dayCell(
                                        context,
                                        cells[j]!,
                                        byDay[_dayKey(cells[j]!)],
                                        now,
                                      ),
                                    ),
                              j,
                            ),
                        ],
                      ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          Text(
            context.l10n.calendarHint,
            style: Theme.of(context)
                .textTheme
                .labelSmall
                ?.copyWith(color: context.onSurfaceMuted),
          ),
        ],
      ),
    );
  }

  Widget _dayCell(
    BuildContext context,
    DateTime date,
    List<MoodEntry>? entries,
    DateTime now,
  ) {
    final isToday = date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
    final isFuture = date.isAfter(now);
    final mood =
        (entries == null || entries.isEmpty) ? null : entries.first.mood;

    Widget cell = Container(
      decoration: BoxDecoration(
        color: mood != null
            ? mood.color
            : (isFuture ? Colors.transparent : context.faintTint),
        borderRadius: BorderRadius.circular(8),
        border: isToday
            ? Border.all(color: context.onSurface, width: 2)
            : (mood == null && !isFuture
                ? Border.all(color: context.hairline)
                : null),
      ),
      child: Center(
        child: Text(
          '${date.day}',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: mood != null ? _onMood(mood.color) : context.onSurfaceFaint,
              ),
        ),
      ),
    );

    if (isFuture) return cell;

    final semanticsLabel = context.l10n.calendarDaySemantics(
      DateFormat.MMMd().format(date),
      mood?.label ?? context.l10n.noEntry,
    );

    cell = Tooltip(
      message: semanticsLabel,
      excludeFromSemantics: true,
      child: Semantics(
        button: mood != null,
        label: semanticsLabel,
        excludeSemantics: true,
        child: cell,
      ),
    );

    if (mood == null) return cell;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => _showDaySheet(context, date, entries!),
      child: cell,
    );
  }

  void _showDaySheet(
    BuildContext context,
    DateTime date,
    List<MoodEntry> entries,
  ) {
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.65,
        ),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(24),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 10),
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        DateFormat('EEEE, MMMM d').format(date),
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        context.l10n.checkInsThatDay(entries.length),
                        style: theme.textTheme.labelMedium
                            ?.copyWith(color: context.onSurfaceMuted),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: Column(
                    children: [
                      for (final entry in entries) _entryRow(sheetContext, entry),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _entryRow(BuildContext context, MoodEntry entry) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: entry.mood.color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: entry.mood.color.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MoodFace(mood: entry.mood, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${entry.mood.label} · '
                  '${DateFormat.jm().format(entry.loggedAt)}',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                if (entry.note != null && entry.note!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(entry.note!, style: theme.textTheme.bodyMedium),
                ],
                if (entry.triggers.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final trigger in entry.triggers)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: trigger.color.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(trigger.icon, size: 12, color: trigger.color),
                              const SizedBox(width: 4),
                              Text(trigger.label,
                                  style: theme.textTheme.labelSmall),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Readable day-number color on a mood swatch.
  static Color _onMood(Color color) => color.computeLuminance() > 0.45
      ? const Color(0xE6000000)
      : Colors.white;

  static String _dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';
}