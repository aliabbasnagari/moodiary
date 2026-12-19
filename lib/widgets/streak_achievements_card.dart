import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/achievement.dart';
import '../state/achievements_provider.dart';
import '../state/goals_provider.dart';
import 'app_card.dart';

/// Card celebrating the user's current logging streak and unlocked
/// achievements.
///
/// The "new achievement" celebration is an inline, non-modal banner (never a
/// dialog or snackbar) so it can't intercept taps elsewhere in the app.
class StreakAchievementsCard extends ConsumerWidget {
  const StreakAchievementsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(moodStatsProvider);
    final progress = ref.watch(achievementProgressProvider);
    final newlyUnlocked = ref.watch(newlyUnlockedProvider);
    final loggedToday = ref.watch(entriesTodayProvider) > 0;

    if (stats.totalEntries == 0) return const SizedBox.shrink();

    final isNew = newlyUnlocked.map((p) => p.achievement.id).toSet();
    final unlockedCount = progress.where((p) => p.unlocked).length;

    return AppCard(
      margin: const EdgeInsets.only(bottom: 16),
      borderColor: const Color(0xFFFFC857),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.emoji_events, color: Color(0xFFE6A817)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Streak & Achievements',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              Text(
                '$unlockedCount / ${progress.length} unlocked',
                style: Theme.of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(color: context.onSurfaceMuted),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _StreakHero(
            currentStreak: stats.currentStreak,
            protectedDays: stats.protectedDays,
            loggedToday: loggedToday,
          ),
          if (newlyUnlocked.isNotEmpty) ...[
            const SizedBox(height: 12),
            _CelebrationBanner(
              count: newlyUnlocked.length,
              firstTitle: newlyUnlocked.first.achievement.title,
              onCelebrate: () => ref
                  .read(celebratedAchievementsProvider.notifier)
                  .markCelebrated(newlyUnlocked
                      .map((p) => p.achievement.id)),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            'Achievements',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 16,
            alignment: WrapAlignment.start,
            children: [
              for (final p in progress)
                _AchievementBadge(
                  progress: p,
                  isNew: isNew.contains(p.achievement.id),
                  onTap: () => _showDetail(
                      context, p, isNew.contains(p.achievement.id)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static void _showDetail(
      BuildContext context, AchievementProgress p, bool isNew) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AchievementDetailSheet(progress: p, isNew: isNew),
    );
  }
}

class _StreakHero extends StatelessWidget {
  const _StreakHero({
    required this.currentStreak,
    required this.protectedDays,
    required this.loggedToday,
  });

  final int currentStreak;
  final int protectedDays;
  final bool loggedToday;

  @override
  Widget build(BuildContext context) {
    final active = currentStreak > 0;
    final status = currentStreak == 0
        ? 'Log today to start a new streak.'
        : loggedToday
            ? 'Today\u2019s logged — nicely done.'
            : 'Log today to keep the streak alive.';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.cardSurface,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            (active ? const Color(0xFFE64A19) : Colors.orange)
                .withValues(alpha: 0.14),
            (active ? const Color(0xFFE64A19) : Colors.orange)
                .withValues(alpha: 0.03),
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: active ? const Color(0xFFE64A19) : context.hairline,
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.local_fire_department,
                color: active ? const Color(0xFFE64A19) : context.onSurfaceFaint,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$currentStreak day${currentStreak == 1 ? '' : 's'} in a row',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      status,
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
          // Streak-freeze moment: weekly-goal protection kept the run alive
          // across a missed day (PHASES.md Phase 5).
          if (protectedDays > 0) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.ac_unit, size: 14, color: Color(0xFF4A90E2)),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    protectedDays == 1
                        ? '1 missed day covered — your weekly goal kept the streak alive.'
                        : '$protectedDays missed days covered — your weekly goal kept the streak alive.',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: const Color(0xFF4A90E2)),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _CelebrationBanner extends StatelessWidget {
  const _CelebrationBanner({
    required this.count,
    required this.firstTitle,
    required this.onCelebrate,
  });

  final int count;
  final String firstTitle;
  final VoidCallback onCelebrate;

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFFFC857);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: gold.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: gold),
      ),
      child: Row(
        children: [
          const Icon(Icons.celebration, color: Color(0xFFE6A817)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              count == 1
                  ? 'New achievement: $firstTitle'
                  : '$count new achievements unlocked',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: onCelebrate,
            child: const Text('Celebrate'),
          ),
        ],
      ),
    );
  }
}

class _AchievementBadge extends StatelessWidget {
  const _AchievementBadge({
    required this.progress,
    required this.isNew,
    required this.onTap,
  });

  final AchievementProgress progress;
  final bool isNew;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final a = progress.achievement;
    final unlocked = progress.unlocked;
    final tier = a.tier;

    return SizedBox(
      width: 92,
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            Stack(
              children: [
                SizedBox(
                  width: 58,
                  height: 58,
                  child: CustomPaint(
                    painter: _ProgressRing(
                      progress: progress.fraction,
                      fillColor: unlocked
                          ? tier.color.withValues(alpha: 0.16)
                          : context.faintTint,
                      trackColor: context.hairline.withValues(alpha: 0.6),
                      valueColor: unlocked
                          ? tier.color
                          : tier.color.withValues(alpha: 0.55),
                    ),
                    child: Center(
                      child: Icon(
                        a.icon,
                        size: 24,
                        color: unlocked ? tier.color : context.onSurfaceFaint,
                      ),
                    ),
                  ),
                ),
                if (isNew)
                  Positioned(
                    right: 4,
                    top: 4,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE6A817),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Theme.of(context).colorScheme.surface,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              a.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: unlocked ? context.onSurface : context.onSurfaceMuted,
                  ),
            ),
            const SizedBox(height: 2),
            Text(
              unlocked ? 'Unlocked' : '${progress.current} / ${progress.target}',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: unlocked ? tier.color : context.onSurfaceFaint,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AchievementDetailSheet extends ConsumerWidget {
  const _AchievementDetailSheet({required this.progress, required this.isNew});

  final AchievementProgress progress;
  final bool isNew;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = progress.achievement;
    final tier = a.tier;
    final unlocked = progress.unlocked;

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.onSurfaceFaint,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: tier.color.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                      border: Border.all(color: tier.color, width: 2),
                    ),
                    child: Icon(a.icon, color: tier.color, size: 26),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          a.title,
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${tier.label} achievement',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: tier.color),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                a.description,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: context.onSurfaceMuted),
              ),
              const SizedBox(height: 16),
              if (unlocked)
                Row(
                  children: [
                    Icon(Icons.check_circle, color: tier.color, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Unlocked',
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700, color: tier.color),
                    ),
                  ],
                )
              else ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress.fraction,
                    minHeight: 8,
                    backgroundColor: context.hairline.withValues(alpha: 0.5),
                    valueColor: AlwaysStoppedAnimation(tier.color),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${progress.current} / ${progress.target} · ${progress.remaining} to go',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: context.onSurfaceMuted),
                ),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  if (isNew)
                    FilledButton.tonalIcon(
                      onPressed: () {
                        ref
                            .read(celebratedAchievementsProvider.notifier)
                            .markCelebrated([a.id]);
                        Navigator.pop(context);
                      },
                      icon: const Icon(Icons.celebration, size: 20),
                      label: const Text('Celebrate'),
                    )
                  else
                    const SizedBox.shrink(),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProgressRing extends CustomPainter {
  const _ProgressRing({
    required this.progress,
    required this.fillColor,
    required this.trackColor,
    required this.valueColor,
  });

  final double progress;
  final Color fillColor;
  final Color trackColor;
  final Color valueColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 5.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - strokeWidth / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(center, radius, Paint()..color = fillColor);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = trackColor,
    );
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * progress.clamp(0.0, 1.0),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..color = valueColor,
    );
  }

  @override
  bool shouldRepaint(covariant _ProgressRing old) =>
      old.progress != progress ||
      old.fillColor != fillColor ||
      old.trackColor != trackColor ||
      old.valueColor != valueColor;
}