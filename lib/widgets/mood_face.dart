import 'package:flutter/material.dart';

import '../models/mood.dart';
import 'mood_face_painter.dart';

/// Convenience wrapper around [MoodFacePainter] so callers don't have to
/// build a `CustomPaint` + `SizedBox` every time.
/// This widget is used in the mood selection screen and the mood history screen.
class MoodFace extends StatelessWidget {
  const MoodFace({
    super.key,
    required this.mood,
    required this.size,
    this.animation = 0,
    this.semanticLabel,
  });

  final Mood mood;
  final double size;
  final double animation;

  /// Screen-reader label; set only where the face is the sole mood
  /// indicator (elsewhere visible text already names the mood).
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final face = SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: MoodFacePainter(
          mood: mood,
          animation: animation
        ),
      ),
    );
    if (semanticLabel == null) return face;
    return Semantics(
      label: semanticLabel,
      excludeSemantics: true,
      child: face,
    );
  }
}

