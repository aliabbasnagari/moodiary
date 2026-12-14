import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../models/mood.dart';
import '../state/mood_entries_provider.dart';
import 'app_card.dart';

/// A line chart of average mood per day over the last 14 or 30 days.
///
/// Mood valence is mapped to a 0–4 scale (Awful at the bottom, Happy at the
/// top). Days without a log are left as gaps and the line connects the days
/// that do have data.
class MoodTrendChart extends ConsumerStatefulWidget {
  const MoodTrendChart({super.key});

  @override
  ConsumerState<MoodTrendChart> createState() => _MoodTrendChartState();
}

class _MoodTrendChartState extends ConsumerState<MoodTrendChart> {
  int _days = 30;

  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(moodEntriesProvider);
    final now = DateTime.now();

    // Oldest -> newest, one optional valence (0–4) per day.
    final series = <double?>[
      for (int i = _days - 1; i >= 0; i--)
        _averageMoodOn(entries, DateTime(now.year, now.month, now.day - i)),
    ];
    final loggedDays = series.where((v) => v != null).length;

    final rangeStart = DateTime(now.year, now.month, now.day - (_days - 1));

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
                'Mood trend',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 14, label: Text('14 days')),
                  ButtonSegment(value: 30, label: Text('30 days')),
                ],
                selected: {_days},
                showSelectedIcon: false,
                onSelectionChanged: (selection) =>
                    setState(() => _days = selection.first),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (loggedDays < 2)
            Text(
              'Log moods on at least two different days to see your trend.',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: context.onSurfaceMuted),
            )
          else
            Semantics(
              label: 'Line chart of daily mood over the last $_days days. '
                  '$loggedDays ${loggedDays == 1 ? 'day' : 'days'} logged.',
              excludeSemantics: true,
              child: CustomPaint(
                size: const Size.fromHeight(120),
                painter: _TrendPainter(
                  series,
                  gridColor: context.hairline,
                ),
              ),
            ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                DateFormat('MMM d').format(rangeStart),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: context.onSurfaceFaint,
                    ),
              ),
              const Spacer(),
              Text(
                DateFormat('MMM d').format(now),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: context.onSurfaceFaint,
                    ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Average valence (0–4) of everything logged on [day], or null.
  static double? _averageMoodOn(List<MoodEntry> entries, DateTime day) {
    double sum = 0;
    var count = 0;
    for (final entry in entries) {
      final at = entry.loggedAt;
      if (at.year == day.year &&
          at.month == day.month &&
          at.day == day.day) {
        sum += (Mood.values.length - 1 - entry.mood.index).toDouble();
        count++;
      }
    }
    return count == 0 ? null : sum / count;
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter(this.series, {required this.gridColor});

  /// Valence per day (oldest -> newest); null means nothing logged that day.
  final List<double?> series;

  /// Color of the faint horizontal grid lines.
  final Color gridColor;

  static const Color _accent = Color(0xFFE6A817);
  static const double _left = 14;
  static const double _right = 14;
  static const double _top = 6;
  static const double _bottom = 6;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final plotWidth = width - _left - _right;
    final plotHeight = height - _top - _bottom;

    double xAt(int index) => _left +
        (series.length == 1
            ? plotWidth / 2
            : index * plotWidth / (series.length - 1));
    double yAt(double value) => _top + plotHeight * (1 - value / 4);

    // Grid lines at each mood level, with a mood-colored dot as legend.
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (double level = 0; level <= 4; level++) {
      final y = yAt(level);
      canvas.drawLine(Offset(_left, y), Offset(width - _right, y), gridPaint);
      final mood = Mood.values[(4 - level.toInt())];
      canvas.drawCircle(Offset(6, y), 3, Paint()..color = mood.color);
    }

    final points = <Offset>[
      for (int i = 0; i < series.length; i++)
        if (series[i] != null) Offset(xAt(i), yAt(series[i]!)),
    ];
    if (points.isEmpty) return;

    // Soft area fill under the line.
    final area = Path()
      ..moveTo(points.first.dx, height - _bottom);
    for (final point in points) {
      area.lineTo(point.dx, point.dy);
    }
    area
      ..lineTo(points.last.dx, height - _bottom)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, height),
          [
            _accent.withValues(alpha: 0.22),
            _accent.withValues(alpha: 0.02),
          ],
        ),
    );

    // The trend line itself.
    final line = Path()
      ..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      line.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = _accent
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Dots at every logged day.
    for (final point in points) {
      canvas.drawCircle(point, 3.5, Paint()..color = Colors.white);
      canvas.drawCircle(
        point,
        3.5,
        Paint()
          ..color = _accent
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_TrendPainter oldDelegate) =>
      oldDelegate.series != series || oldDelegate.gridColor != gridColor;
}
