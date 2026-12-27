import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/context.dart';
import '../state/mood_forecast_provider.dart';
import '../screens/coping_library_screen.dart';
import 'app_card.dart';

/// A card that forecasts today's mood from recent patterns.
class MoodForecastCard extends ConsumerWidget {
  const MoodForecastCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final forecast = ref.watch(moodForecastProvider);

    if (forecast.confidence == 0) {
      return AppCard(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(Icons.insights_outlined, color: context.onSurfaceMuted),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.todaysForecast,
                    style:
                        Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                  ),
                  const SizedBox(height: 2),
                   Text(
                     forecast.reason,
                     style: Theme.of(context)
                         .textTheme
                         .bodySmall
                         ?.copyWith(color: context.onSurfaceMuted),
                   ),
                 ],
               ),
             ),
           ],
         ),
       );
    }

    final color = _colorFor(forecast.score);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardSurface,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: 0.14),
            color.withValues(alpha: 0.04),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 1.5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Gauge
          SizedBox(
            width: 72,
            height: 72,
            child: CustomPaint(
              painter: _GaugePainter(value: forecast.score, color: color),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.todaysForecast,
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(color: context.onSurfaceMuted),
                ),
                Text(
                  forecast.label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  forecast.reason,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                // Contributing factors
                for (final f in forecast.factors)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Icon(
                          _iconFor(f.name),
                          size: 14,
                          color: color,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                          f.detail,
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(color: context.onSurface),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 2),
                Text(
                  context.l10n.confidencePercent(
                      (forecast.confidence * 100).toStringAsFixed(0)),
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(color: context.onSurfaceMuted),
                ),
                // A natural, non-pushy moment to offer the coping library
                // when today's forecast is low (PHASES.md Phase 4).
                if (forecast.score < 0.35) ...[
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () => Navigator.push<void>(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const CopingLibraryScreen(),
                      ),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: color,
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      alignment: Alignment.centerLeft,
                    ),
                    child: Text(context.l10n.feelingLowTryCopingTool),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _colorFor(double score) {
    if (score >= 0.7) return const Color(0xFF8AC926);
    if (score >= 0.5) return const Color(0xFFFFC857);
    if (score >= 0.35) return const Color(0xFF4A90E2);
    return const Color(0xFFE76F51);
  }

  IconData _iconFor(String name) {
    switch (name) {
      case 'Recent mood':
        return Icons.trending_up;
      case 'Time of day':
        return Icons.schedule;
      default:
        return Icons.label_outline;
    }
  }
}

class _GaugePainter extends CustomPainter {
  final double value;
  final Color color;

  _GaugePainter({required this.value, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 6;

    final backgroundPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.15);

    final valuePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..color = color;

    // Full circle track, then the value arc starting at top.
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2,
      false,
      backgroundPaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2 * value,
      false,
      valuePaint,
    );

    // Center percentage.
    final textPainter = TextPainter(
      text: TextSpan(
        text: (value * 100).toStringAsFixed(0),
        style: TextStyle(
          color: color,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
        canvas,
        Offset(center.dx - textPainter.width / 2,
            center.dy - textPainter.height / 2));
  }

  @override
  bool shouldRepaint(covariant _GaugePainter oldDelegate) =>
      oldDelegate.value != value || oldDelegate.color != color;
}
