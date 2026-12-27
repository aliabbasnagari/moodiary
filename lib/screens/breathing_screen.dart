import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/coping_content.dart';
import '../l10n/context.dart';
import '../models/coping.dart';
import '../state/coping_provider.dart';
import '../widgets/app_card.dart';

/// Box breathing: a 4-4-4-4 cycle drawn as an expanding/contracting circle.
///
/// One session is four rounds. Completion is recorded only when the session
/// finishes — automatically after four rounds, or via "Finish session".
class BreathingScreen extends ConsumerStatefulWidget {
  const BreathingScreen({super.key});

  @override
  ConsumerState<BreathingScreen> createState() => _BreathingScreenState();
}

class _BreathingScreenState extends ConsumerState<BreathingScreen>
    with SingleTickerProviderStateMixin {
  static const int roundsPerSession = 4;
  static const int phaseSeconds = 4;
  static const Duration cycle = Duration(seconds: phaseSeconds * 4);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: cycle,
  )..repeat();

  int _rounds = 0;
  double _lastValue = 0;
  bool _finished = false;
  bool _recorded = false;

  static const Color _calm = Color(0xFF4A90E2);

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTick);
  }

  @override
  void dispose() {
    _controller.removeListener(_onTick);
    _controller.dispose();
    super.dispose();
  }

  void _onTick() {
    final value = _controller.value;
    if (value < _lastValue && !_finished) {
      // Wrapped around — one full round completed.
      _rounds++;
      if (_rounds >= roundsPerSession) {
        _completeSession();
      } else {
        setState(() {});
      }
    }
    _lastValue = value;
  }

  String _phaseLabel(BuildContext context) {
    final v = _controller.value;
    if (v < 0.25) return context.l10n.breatheIn;
    if (v < 0.5) return context.l10n.hold;
    if (v < 0.75) return context.l10n.breatheOut;
    return context.l10n.hold;
  }

  /// Circle scale for the current animation position.
  double get _scale {
    const minScale = 0.55;
    final v = _controller.value;
    if (v < 0.25) {
      return minScale +
          (1 - minScale) * Curves.easeInOut.transform(v / 0.25);
    }
    if (v < 0.5) return 1;
    if (v < 0.75) {
      final t = Curves.easeInOut.transform((v - 0.5) / 0.25);
      return 1 - (1 - minScale) * t;
    }
    return minScale;
  }

  Future<void> _completeSession() async {
    if (_recorded) return;
    _recorded = true;
    _controller.stop();
    if (mounted) setState(() => _finished = true);
    await ref.read(copingProvider.notifier).record(CopingTool.breathing);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.breathingSessionComplete)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final guide = copingGuides[CopingTool.breathing]!;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.boxBreathing),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Text(
                  guide.intro,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: context.onSurfaceMuted),
                ),
                const SizedBox(height: 16),
                if (_finished)
                  _CompletedPanel(onDone: () => Navigator.pop(context))
                else
                  Column(
                    children: [
                      SizedBox(
                        height: 220,
                        child: AnimatedBuilder(
                          animation: _controller,
                          builder: (context, _) => CustomPaint(
                            painter: _BreathingPainter(
                              scale: _scale,
                              color: _calm,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _phaseLabel(context),
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: _calm,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.l10n.roundOf(
                            math.min(_rounds + 1, roundsPerSession),
                            roundsPerSession),
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: context.onSurfaceMuted),
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: _completeSession,
                        child: Text(context.l10n.finishSession),
                      ),
                    ],
                  ),
                const SizedBox(height: 24),
                Text(
                  context.l10n.howItWorks,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                for (int i = 0; i < guide.steps.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${i + 1}.',
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(
                                color: context.onSurfaceMuted,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            guide.steps[i],
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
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
}

class _CompletedPanel extends StatelessWidget {
  const _CompletedPanel({required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      borderColor: const Color(0xFF4A90E2).withValues(alpha: 0.5),
      child: Column(
        children: [
          const Icon(Icons.check_circle, color: Color(0xFF4A90E2), size: 40),
          const SizedBox(height: 8),
          Text(
            context.l10n.sessionComplete,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            context.l10n.fourRoundsDone,
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: context.onSurfaceMuted),
          ),
          const SizedBox(height: 8),
          FilledButton(
              onPressed: onDone, child: Text(context.l10n.done)),
        ],
      ),
    );
  }
}

class _BreathingPainter extends CustomPainter {
  const _BreathingPainter({required this.scale, required this.color});

  final double scale;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = math.min(size.width, size.height) / 2 - 8;

    // Fixed track ring.
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color.withValues(alpha: 0.25);
    canvas.drawCircle(center, maxRadius, track);

    // Breathing disc: soft glow + solid core.
    final radius = maxRadius * scale;
    final glow = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18)
      ..color = color.withValues(alpha: 0.35);
    canvas.drawCircle(center, radius, glow);

    final core = Paint()..color = color.withValues(alpha: 0.85);
    canvas.drawCircle(center, radius, core);

    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = color;
    canvas.drawCircle(center, radius, rim);
  }

  @override
  bool shouldRepaint(covariant _BreathingPainter oldDelegate) =>
      oldDelegate.scale != scale || oldDelegate.color != color;
}