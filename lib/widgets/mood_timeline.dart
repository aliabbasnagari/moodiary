import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../l10n/context.dart';
import '../models/mood.dart';
import '../models/trigger.dart';
import '../state/mood_entries_provider.dart';
import 'app_card.dart';
import 'mood_entry_edit_dialog.dart';
import 'mood_face.dart';

class MoodTimeline extends ConsumerWidget {
  const MoodTimeline({
    super.key,
    this.emptyHint,
  });

  final String? emptyHint;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(recentMoodEntriesProvider);

    if (entries.isEmpty) {
      return _emptyState(context,
          hint: emptyHint ?? context.l10n.tapAFaceAbove);
    }

    // 240 (not 220): a card with trigger chips *and* a note needs ~221px;
    // 220 overflowed by 1px and painted the striped overflow indicator.
    return SizedBox(
      height: 240,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: entries.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) => Center(
          child: _TimelineCard(entry: entries[i]),
        ),
      ),
    );
  }

  Widget _emptyState(BuildContext context, {required String hint}) {
    return SizedBox(
      height: 160,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.note_add_outlined,
              size: 48,
              color: context.onSurfaceFaint,
            ),
            const SizedBox(height: 12),
            Text(
              context.l10n.noMoodsYet,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(color: context.onSurfaceMuted),
            ),
            Text(
              hint,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: context.onSurfaceFaint),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimelineCard extends ConsumerStatefulWidget {
  const _TimelineCard({required this.entry});

  final MoodEntry entry;

  @override
  ConsumerState<_TimelineCard> createState() => _TimelineCardState();
}

class _TimelineCardState extends ConsumerState<_TimelineCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _playAnimation() {
    _controller.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final dateLabel = _formatDate(entry.loggedAt);
    final timeLabel = DateFormat.jm().format(entry.loggedAt);

    return GestureDetector(
      onTap: _playAnimation,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final t = _controller.value;
          final wobble = t == 0 ? 0.0 : (1 - (2 * t - 1) * (2 * t - 1));
          final scale = 1 + 0.08 * wobble;
          final translateY = -10 * wobble;

          return Transform.scale(
            scale: scale,
            child: Transform.translate(
              offset: Offset(0, translateY),
              child: Container(
                width: 160.0,
                padding: const EdgeInsets.all(14.0),
                 decoration: BoxDecoration(
                   color: context.cardSurface,
                   gradient: LinearGradient(
                     begin: Alignment.topLeft,
                     end: Alignment.bottomRight,
                     colors: [
                       entry.mood.color.withValues(alpha: 0.15),
                       entry.mood.color.withValues(alpha: 0.05),
                     ],
                   ),
                   borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: entry.mood.color.withValues(alpha: 0.15),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    MoodFace(
                      mood: entry.mood,
                      size: 72.0,
                      animation: _controller.value,
                      semanticLabel:
                          context.l10n.moodSemantic(entry.mood.label),
                    ),
                    const SizedBox(height: 6),
                    Column(
                      children: [
                        if (entry.triggers.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final trigger
                                    in entry.triggers.take(2))
                                  Padding(
                                    padding: const EdgeInsets.only(right: 4),
                                    child: _TriggerChip(trigger: trigger),
                                  ),
                              ],
                            ),
                          ),
                        if (entry.note != null && entry.note!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                               decoration: BoxDecoration(
                                 color: context.faintTint,
                                 borderRadius: BorderRadius.circular(8),
                               ),
                               child: Text(
                                 entry.note!,
                                 style: Theme.of(context)
                                     .textTheme
                                     .bodySmall
                                     ?.copyWith(
                                       color: context.onSurface,
                                     ),
                                 maxLines: 1,
                                 overflow: TextOverflow.ellipsis,
                               ),
                            ),
                          ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Flexible + ellipsis: the date chip must shrink
                            // to the card width under long labels or large
                            // text scales instead of overflowing the Row.
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: entry.mood.color.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  dateLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: entry.mood.color,
                                      ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                         Text(
                           timeLabel,
                           style: Theme.of(context)
                               .textTheme
                               .labelSmall
                               ?.copyWith(color: context.onSurfaceMuted),
                         ),
                         const SizedBox(height: 4),
                         Row(
                           mainAxisSize: MainAxisSize.min,
                           children: [
                              _CardActionIcon(
                               icon: Icons.edit_outlined,
                               tooltip: context.l10n.editEntry,
                               onTap: () => _showEditDialog(context),
                             ),
                             const SizedBox(width: 8),
                             _CardActionIcon(
                               icon: Icons.delete_outline,
                               tooltip: context.l10n.deleteEntry,
                               onTap: () => _confirmDelete(context),
                             ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showEditDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => MoodEntryEditDialog(entry: widget.entry),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.deleteEntryTitle),
        content: Text(context.l10n.deleteEntryBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      HapticFeedback.mediumImpact();
      final removed = widget.entry;
      final notifier = ref.read(moodEntriesProvider.notifier);
      notifier.removeEntry(removed.id);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(context.l10n.entryDeleted),
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: context.l10n.undo,
            onPressed: () {
              HapticFeedback.selectionClick();
              notifier.addEntry(removed);
            },
          ),
        ));
    }
  }

  String _formatDate(DateTime when) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(when.year, when.month, when.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return context.l10n.today;
    if (diff == 1) return context.l10n.yesterday;
    return DateFormat('EEE, MMM d').format(when);
  }
}

class _CardActionIcon extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _CardActionIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Icon(icon, size: 16, color: context.onSurfaceMuted),
      ),
    );
  }
}

class _TriggerChip extends StatelessWidget {
  const _TriggerChip({required this.trigger});

  final Trigger trigger;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: trigger.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(trigger.icon, size: 11, color: trigger.color),
          const SizedBox(width: 3),
          Text(
            trigger.label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: context.onSurface,
                  fontSize: 10,
                ),
          ),
        ],
      ),
    );
  }
}
