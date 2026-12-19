import 'package:flutter/material.dart';

/// The self-help tools in the coping library (PHASES.md Phase 4).
///
/// Deliberately small, curated, and offline. These are self-reflection
/// tools, not medical advice — no diagnosis, no claims.
enum CopingTool {
  breathing('Box breathing', Icons.air),
  grounding('5-4-3-2-1 grounding', Icons.back_hand),
  thoughtRecord('Thought record', Icons.edit_note);

  const CopingTool(this.title, this.icon);

  final String title;
  final IconData icon;

  /// One-line description shown on the library card.
  String get description => switch (this) {
        CopingTool.breathing =>
          'A steady 4-4-4-4 rhythm to settle your body before you judge the day.',
        CopingTool.grounding =>
          'Use your five senses to come back to the present moment.',
        CopingTool.thoughtRecord =>
          'Write down a heavy thought, weigh the evidence, and rewrite it fairly.',
      };
}

/// One saved thought record — the micro-journal behind [CopingTool.thoughtRecord].
class ThoughtRecord {
  const ThoughtRecord({
    required this.at,
    required this.situation,
    required this.thought,
    required this.evidence,
    required this.balanced,
  });

  final DateTime at;
  final String situation;
  final String thought;
  final String evidence;
  final String balanced;

  Map<String, dynamic> toJson() => {
        'at': at.millisecondsSinceEpoch,
        'situation': situation,
        'thought': thought,
        'evidence': evidence,
        'balanced': balanced,
      };

  factory ThoughtRecord.fromJson(Map<String, dynamic> json) => ThoughtRecord(
        at: DateTime.fromMillisecondsSinceEpoch(json['at'] as int),
        situation: json['situation'] as String? ?? '',
        thought: json['thought'] as String? ?? '',
        evidence: json['evidence'] as String? ?? '',
        balanced: json['balanced'] as String? ?? '',
      );
}