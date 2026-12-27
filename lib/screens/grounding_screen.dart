import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/coping_content.dart';
import '../l10n/context.dart';
import '../models/coping.dart';
import '../state/coping_provider.dart';
import '../widgets/app_card.dart';

/// The 5-4-3-2-1 grounding checklist.
///
/// Completion is recorded when all five senses are checked and "Complete"
/// is tapped — the checking itself is the exercise.
class GroundingScreen extends ConsumerStatefulWidget {
  const GroundingScreen({super.key});

  @override
  ConsumerState<GroundingScreen> createState() => _GroundingScreenState();
}

class _GroundingScreenState extends ConsumerState<GroundingScreen> {
  final Set<int> _checked = {};
  bool _completed = false;

  List<String> get _steps => copingGuides[CopingTool.grounding]!.steps;

  Future<void> _complete() async {
    if (_completed) return;
    setState(() => _completed = true);
    await ref.read(copingProvider.notifier).record(CopingTool.grounding);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.groundingComplete)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final guide = copingGuides[CopingTool.grounding]!;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.groundingTitle),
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
                AppCard(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 4),
                  child: Column(
                    children: [
                      for (int i = 0; i < _steps.length; i++)
                        CheckboxListTile(
                          value: _checked.contains(i),
                          onChanged: _completed
                              ? null
                              : (v) => setState(() {
                                    if (v == true) {
                                      _checked.add(i);
                                    } else {
                                      _checked.remove(i);
                                    }
                                  }),
                          title: Text(_steps[i]),
                          contentPadding: EdgeInsets.zero,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _checked.length == _steps.length && !_completed
                      ? _complete
                      : null,
                  child: Text(
                      _completed
                          ? context.l10n.completed
                          : context.l10n.complete),
                ),
                if (guide.note != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    guide.note!,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: context.onSurfaceMuted),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}