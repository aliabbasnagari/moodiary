import '../models/coping.dart';

/// A step-by-step guide for one coping tool — curated static content,
/// offline, no medical claims.
class CopingGuide {
  const CopingGuide({required this.intro, required this.steps, this.note});

  final String intro;
  final List<String> steps;

  /// Gentle safety-net wording shown at the bottom (non-clinical).
  final String? note;
}

const Map<CopingTool, CopingGuide> copingGuides = {
  CopingTool.breathing: CopingGuide(
    intro: 'Box breathing slows your heart rate and gives your attention a '
        'job. No experience needed — just follow the circle.',
    steps: [
      'Sit comfortably and plant both feet on the floor.',
      'Breathe in through your nose as the circle grows (4 counts).',
      'Hold gently as it stays full (4 counts).',
      'Breathe out through your mouth as it shrinks (4 counts).',
      'Hold empty for 4 counts, then repeat — four rounds is one session.',
    ],
  ),
  CopingTool.grounding: CopingGuide(
    intro: 'The 5-4-3-2-1 technique pulls attention out of the spiral and '
        'into the room you are actually in.',
    steps: [
      'Name 5 things you can see — out loud or in your head.',
      'Name 4 things you can feel — your feet, the chair, your sleeve.',
      'Name 3 things you can hear, however faint.',
      'Name 2 things you can smell (or simply the air around you).',
      'Name 1 thing you can taste — or one steady thing about right now.',
    ],
    note: 'Grounding works best when you slow down. Pausing between steps is '
        'part of the practice, not a mistake.',
  ),
  CopingTool.thoughtRecord: CopingGuide(
    intro: 'A thought record from CBT: catch the thought, test it like a '
        'lawyer tests evidence, and write a fairer verdict.',
    steps: [
      'Write the situation — where you were, what happened, who was there.',
      'Write the thought exactly as it landed, heat and all.',
      'List the evidence for and against it. Facts, not feelings.',
      'Write a balanced thought you could believe — not forced positivity, '
          'just fairness.',
    ],
    note: 'This is a self-reflection tool, not medical advice. If things feel '
        'heavier than you can carry, the crisis resources are one tap away.',
  ),
};