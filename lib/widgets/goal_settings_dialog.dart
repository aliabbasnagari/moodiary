import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/context.dart';
import '../models/goal.dart';
import '../state/goals_provider.dart';

/// Opens the "Logging goal" dialog with the daily/weekly target picker.
///
/// Shared by the [GoalProgressCard] on the Log tab and the Settings screen.
Future<void> showGoalSettingsDialog(BuildContext context, WidgetRef ref) {
  final current = ref.read(goalsProvider);
  GoalType type = current.type;
  int daily = current.dailyTarget;
  int weekly = current.weeklyTarget;

  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Text(context.l10n.loggingGoal),
            content: SizedBox(
              width: 300,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SegmentedButton<GoalType>(
                    segments: [
                      ButtonSegment(
                        value: GoalType.daily,
                        label: Text(context.l10n.daily),
                        icon: const Icon(Icons.today),
                      ),
                      ButtonSegment(
                        value: GoalType.weekly,
                        label: Text(context.l10n.weekly),
                        icon: const Icon(Icons.date_range),
                      ),
                    ],
                    selected: {type},
                    onSelectionChanged: (s) => setState(() => type = s.first),
                  ),
                  const SizedBox(height: 16),
                  if (type == GoalType.daily) ...[
                    Text(context.l10n.checkInsPerDay),
                    const SizedBox(height: 8),
                    _Stepper(
                      value: daily,
                      min: 1,
                      max: 10,
                      onChanged: (v) => setState(() => daily = v),
                    ),
                  ] else ...[
                    Text(context.l10n.checkInsPerWeek),
                    const SizedBox(height: 8),
                    _Stepper(
                      value: weekly,
                      min: 1,
                      max: 28,
                      onChanged: (v) => setState(() => weekly = v),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(context.l10n.cancel),
              ),
              FilledButton(
                onPressed: () {
                  ref
                      .read(goalsProvider.notifier)
                      .set(Goal(
                        type: type,
                        dailyTarget: daily,
                        weeklyTarget: weekly,
                      ));
                  Navigator.pop(context);
                },
                child: Text(context.l10n.save),
              ),
            ],
          );
        },
      );
    },
  );
}

class _Stepper extends StatelessWidget {
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  const _Stepper({
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          icon: const Icon(Icons.remove_circle_outline),
          onPressed: value > min ? () => onChanged(value - 1) : null,
        ),
        SizedBox(
          width: 48,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.add_circle_outline),
          onPressed: value < max ? () => onChanged(value + 1) : null,
        ),
      ],
    );
  }
}