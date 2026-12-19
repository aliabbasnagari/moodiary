import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/coping.dart';
import '../state/coping_provider.dart';
import '../widgets/app_card.dart';
import 'breathing_screen.dart';
import 'crisis_support_screen.dart';
import 'grounding_screen.dart';
import 'thought_record_screen.dart';

/// The coping library: three small, curated, offline self-help tools.
///
/// The content is intentionally non-clinical — self-reflection, not medical
/// advice — and crisis resources stay one tap away from here.
class CopingLibraryScreen extends ConsumerWidget {
  const CopingLibraryScreen({super.key});

  static const Map<CopingTool, Widget> _toolScreens = {
    CopingTool.breathing: BreathingScreen(),
    CopingTool.grounding: GroundingScreen(),
    CopingTool.thoughtRecord: ThoughtRecordScreen(),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counts = ref.watch(copingProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Coping tools'),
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
                  'Small tools for rough moments. Nothing here is medical '
                  'advice — just things that help many people feel a little '
                  'steadier.',
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: context.onSurfaceMuted),
                ),
                const SizedBox(height: 16),
                for (final tool in CopingTool.values)
                  _ToolCard(
                    tool: tool,
                    todayCount: counts[tool] ?? 0,
                    onTap: () => Navigator.push<void>(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => _toolScreens[tool]!,
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.push<void>(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const CrisisSupportScreen(),
                      ),
                    ),
                    child: const Text('Need urgent help instead?'),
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

class _ToolCard extends StatelessWidget {
  const _ToolCard({
    required this.tool,
    required this.todayCount,
    required this.onTap,
  });

  final CopingTool tool;
  final int todayCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(tool.icon, color: context.onSurface),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tool.title,
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tool.description,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: context.onSurfaceMuted),
                    ),
                  ],
                ),
              ),
              if (todayCount > 0)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    todayCount == 1 ? '1× today' : '$todayCount× today',
                    style: Theme.of(context)
                        .textTheme
                        .labelSmall
                        ?.copyWith(color: context.onSurfaceMuted),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}