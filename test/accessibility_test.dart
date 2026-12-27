import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:moodiary/l10n/app_localizations.dart';
import 'package:moodiary/models/mood.dart';
import 'package:moodiary/models/mood_entry_serializers.dart';
import 'package:moodiary/widgets/mood_calendar_heatmap.dart';
import 'package:moodiary/widgets/mood_logging_sheet.dart';
import 'package:moodiary/widgets/mood_picker.dart';
import 'package:moodiary/widgets/mood_timeline.dart';

/// Seeds storage so the notifier's constructor load() picks the entries up.
void _seedPrefs(List<MoodEntry> entries) {
  SharedPreferences.setMockInitialValues({
    'mood_entries_v1': MoodEntrySerializers.encode(entries),
  });
}

/// All non-empty semantics labels in the current tree.
///
/// find.bySemanticsLabel relies on renderObject.debugSemantics being linked,
/// which proves unreliable for nodes inside list items on this Flutter
/// version — walking the semantics owner tree directly is stable.
List<String> _semanticsLabels(WidgetTester tester) {
  final root =
      tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!;
  final labels = <String>[];
  void collect(SemanticsNode node) {
    if (node.label.isNotEmpty) labels.add(node.label);
    node.visitChildren((SemanticsNode child) {
      collect(child);
      return true;
    });
  }
  root.visitChildren((SemanticsNode child) {
    collect(child);
    return true;
  });
  return labels;
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  required List<MoodEntry> entries,
}) async {
  _seedPrefs(entries);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: child),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Enables the semantics tree; the handle must be disposed inside the test
/// body or the end-of-test check fails.
Future<void> _withSemantics(
  WidgetTester tester,
  Future<void> Function() body,
) async {
  final handle = tester.ensureSemantics();
  try {
    await tester.pump();
    await body();
  } finally {
    handle.dispose();
  }
}

void main() {
  testWidgets('every picker face is a labelled button',
      (WidgetTester tester) async {
    await _pump(tester, const MoodPicker(), entries: const []);

    await _withSemantics(tester, () async {
      expect(
        _semanticsLabels(tester),
        containsAll(const [
          'Log Happy',
          'Log Good',
          'Log Neutral',
          'Log Sad',
          'Log Awful',
        ]),
      );

      // Tapping the face opens the logging sheet — the semantics node is
      // the interactive target, not just decoration.
      await tester.tap(find.text('Sad'));
      await tester.pumpAndSettle();
      expect(find.byType(MoodLoggingSheet), findsOneWidget);
    });
  });

  testWidgets('timeline card announces the mood', (WidgetTester tester) async {
    await _pump(
      tester,
      const MoodTimeline(),
      entries: [MoodEntry(mood: Mood.happy, loggedAt: DateTime.now())],
    );

    await _withSemantics(tester, () async {
      // The card's semantics merge into one announcement —
      // 'Happy mood\nToday\n7:16 PM' — so match by substring.
      expect(
        _semanticsLabels(tester).where((l) => l.contains('Happy mood')),
        isNotEmpty,
      );
    });
  });

  testWidgets('calendar days announce date, mood and tappability',
      (WidgetTester tester) async {
    await _pump(
      tester,
      const SingleChildScrollView(child: MoodCalendarHeatmap()),
      entries: [MoodEntry(mood: Mood.sad, loggedAt: DateTime.now())],
    );

    await _withSemantics(tester, () async {
      final now = DateTime.now();
      final today = DateFormat.MMMd().format(now);
      final labels = _semanticsLabels(tester);
      expect(labels, contains('$today: Sad'));

      // Days before any log are announced…
      final yesterday = now.subtract(const Duration(days: 1));
      if (yesterday.month == now.month) {
        expect(labels,
            contains('${DateFormat.MMMd().format(yesterday)}: no entry'));
      }

      // …while future days are inert: never announced.
      final tomorrow = now.add(const Duration(days: 1));
      expect(labels,
          isNot(contains('${DateFormat.MMMd().format(tomorrow)}: no entry')));

      await tester.tap(find.byTooltip('$today: Sad'));
      await tester.pumpAndSettle();
      expect(find.text('1 check-in that day'), findsOneWidget);
    });
  });
}