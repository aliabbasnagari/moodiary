import 'package:flutter/material.dart';

/// Fades and slides its [child] into place on first build.
///
/// Pass each card in a list an incrementing [index] to get a gentle stagger,
/// so a column of cards appears to cascade in rather than pop all at once.
class Reveal extends StatefulWidget {
  const Reveal({
    super.key,
    required this.child,
    this.index = 0,
    this.stagger = const Duration(milliseconds: 70),
    this.duration = const Duration(milliseconds: 360),
    this.slide = const Offset(0, 12),
  });

  final Widget child;

  /// Position in the stagger sequence (0 = first, 1 = next, ...).
  final int index;

  /// Delay added per [index] step.
  final Duration stagger;

  /// How long the fade/slide itself takes once it starts.
  final Duration duration;

  /// Where the child starts from, relative to its final position.
  final Offset slide;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final CurvedAnimation _progress;
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    final total = widget.stagger * widget.index + widget.duration;
    // Fraction of the timeline where this card's reveal begins (0..1).
    final start =
        (widget.stagger * widget.index).inMicroseconds / total.inMicroseconds;
    _controller = AnimationController(vsync: this, duration: total);
    _progress = CurvedAnimation(
      parent: _controller,
      curve: Interval(start, 1.0, curve: Curves.easeOut),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The stagger cascade animates opacity + translate for every card at
    // once; the boundary keeps each animation's repaints inside its own
    // layer instead of dirtying the whole screen every frame.
    return RepaintBoundary(
      child: FadeTransition(
        opacity: _progress,
        child: AnimatedBuilder(
          animation: _progress,
          builder: (context, child) {
            final t = _progress.value;
            return Transform.translate(
              offset: Offset(widget.slide.dx * (1 - t), widget.slide.dy * (1 - t)),
              child: child,
            );
          },
          child: widget.child,
        ),
      ),
    );
  }
}
