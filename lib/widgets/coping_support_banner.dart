import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/mood.dart';
import '../screens/coping_library_screen.dart';
import '../state/mood_entries_provider.dart';
import 'app_card.dart';

/// Session-level dismiss for the support banner — it returns next launch.
final copingBannerDismissedProvider = StateProvider<bool>((ref) => false);

/// A gentle support card shown when today's newest mood is low.
///
/// Not an interruption and not medical advice: it only appears after the
/// user has logged a low mood themselves, and it can be dismissed for the
/// rest of the session.
class CopingSupportBanner extends ConsumerWidget {
  const CopingSupportBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mood = ref.watch(todayMoodProvider);
    final dismissed = ref.watch(copingBannerDismissedProvider);
    if (dismissed || mood == null) return const SizedBox.shrink();
    if (mood != Mood.sad && mood != Mood.awful) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: context.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: mood.color.withValues(alpha: 0.5)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: Icon(Icons.favorite_border, color: mood.color),
        title: const Text(
          'Rough day?',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: const Text(
          'A few small tools can help — breathing, grounding, or a thought record.',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: () => Navigator.push<void>(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const CopingLibraryScreen(),
                ),
              ),
              child: const Text('Open tools'),
            ),
            IconButton(
              icon: const Icon(Icons.close, size: 18),
              onPressed: () => ref
                  .read(copingBannerDismissedProvider.notifier)
                  .state = true,
            ),
          ],
        ),
      ),
    );
  }
}