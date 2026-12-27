import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/context.dart';
import '../models/goal.dart';
import '../state/goals_provider.dart';
import 'app_card.dart';
import 'goal_settings_dialog.dart';

/// A compact card showing today's progress toward the user's logging goal.
///
/// Tapping it opens the goal settings dialog.
class GoalProgressCard extends ConsumerWidget {
  const GoalProgressCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goal = ref.watch(goalsProvider);
    final today = ref.watch(entriesTodayProvider);
    final thisWeek = ref.watch(entriesThisWeekProvider);

    final isDaily = goal.type == GoalType.daily;
    final target = isDaily ? goal.dailyTarget : goal.weeklyTarget;
    final current = isDaily ? today : thisWeek;
    final progress = target == 0 ? 0.0 : (current / target).clamp(0.0, 1.0);
    final done = current >= target;
    final color = done ? const Color(0xFF8AC926) : const Color(0xFFFFC857);

    return Tooltip(
      message: context.l10n.editLoggingGoal,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => showGoalSettingsDialog(context, ref),
          child: Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.cardSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: color.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 56,
                  height: 56,
                  child: CustomPaint(
                    painter: _RingPainter(
                      progress: progress,
                      color: color,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isDaily
                            ? context.l10n.dailyGoal
                            : context.l10n.weeklyGoal,
                        style: Theme.of(context)
                            .textTheme
                            .labelSmall
                            ?.copyWith(color: context.onSurfaceMuted),
                      ),
                      Text(
                        done
                            ? context.l10n.goalReached
                            : context.l10n.currentOfTarget(current, target),
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: done ? const Color(0xFF8AC926) : null,
                            ),
                      ),
                      Text(
                        isDaily
                            ? context.l10n.tapToChangeDailyTarget
                            : context.l10n.tapToChangeWeeklyTarget,
                        style: Theme.of(context)
                            .textTheme
                            .labelSmall
                            ?.copyWith(color: context.onSurfaceMuted),
                      ),
                    ],
                  ),
                ),
                 Icon(
                   Icons.chevron_right,
                   size: 20,
                   color: context.onSurfaceFaint,
                 ),
              ],
            ),
          ),
        ),
      ),
    );
  }

}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color color;

  _RingPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 5;

    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.18);

    final valuePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..color = color;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2,
      false,
      track,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      valuePaint,
    );

    final painter = TextPainter(
      text: TextSpan(
        text: '${(progress * 100).toStringAsFixed(0)}%',
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
        canvas,
        Offset(center.dx - painter.width / 2, center.dy - painter.height / 2));
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.progress != progress || old.color != color;
}
