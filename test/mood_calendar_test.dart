import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:moodiary/main.dart';
import 'package:moodiary/models/mood.dart';
import 'package:moodiary/state/mood_calendar_provider.dart';
import 'package:moodiary/state/mood_entries_provider.dart';
import 'package:moodiary/widgets/mood_calendar_heatmap.dart';
import 'package:moodiary/widgets/mood_logging_sheet.dart';
import 'package:moodiary/widgets/mood_picker.dart';

String _dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

/// find.byTooltip resolves to the internal RawTooltip, so walk up to the
/// IconButton that owns it.
IconButton _navButton(WidgetTester tester, String tooltip) =>
    tester.widget<IconButton>(find.ancestor(
        of: find.byTooltip(tooltip), matching: find.byType(IconButton)));

/// Pumps the app with a tall viewport (the Stats column is long) and logs a
/// Happy mood for today through the real UI.
Future<void> _pumpAndLogToday(WidgetTester tester, {String note = ''}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
  await tester.pumpAndSettle();

  await tester.tap(find.descendant(
      of: find.byType(MoodPicker), matching: find.text('Happy')));
  await tester.pumpAndSettle();

  if (note.isNotEmpty) {
    await tester.enterText(
      find
          .descendant(
              of: find.byType(MoodLoggingSheet), matching: find.byType(TextField))
          .at(1),
      note,
    );
    await tester.pump();
  }

  await tester.tap(find.text('Log Happy'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _openStatsTab(WidgetTester tester) async {
  await tester.tap(find.text('Journal'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Stats'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Mood calendar'));
  await tester.pump();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('entriesByDayProvider', () {
    test('groups entries by calendar day, newest first within a day', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final now = DateTime.now();
      final yesterday = now.subtract(const Duration(days: 1));
      final notifier = container.read(moodEntriesProvider.notifier);
      notifier
        ..addEntry(MoodEntry.restore(
            id: 'a', mood: Mood.happy, loggedAt: now))
        ..addEntry(MoodEntry.restore(
            id: 'b', mood: Mood.sad, loggedAt: yesterday))
        ..addEntry(MoodEntry.restore(
            id: 'c', mood: Mood.good, loggedAt: now));

      final byDay = container.read(entriesByDayProvider);
      expect(byDay.keys, hasLength(2));
      expect(
          byDay[_dayKey(now)]!.map((e) => e.mood).toList(),
          [Mood.happy, Mood.good]);
      expect(byDay[_dayKey(yesterday)]!.single.mood, Mood.sad);
    });
  });

  testWidgets('shows the mood calendar in the stats tab',
      (WidgetTester tester) async {
    await _pumpAndLogToday(tester);
    await _openStatsTab(tester);

    expect(find.text('Mood calendar'), findsOneWidget);
    expect(find.byType(MoodCalendarHeatmap), findsOneWidget);
    expect(
        find.text(DateFormat('MMMM yyyy').format(DateTime.now())),
        findsOneWidget);

    // We are on the current month: forward navigation is disabled.
    expect(_navButton(tester, 'Next month').onPressed, isNull);
  });

  testWidgets('colors today after a log and opens the day sheet on tap',
      (WidgetTester tester) async {
    await _pumpAndLogToday(tester, note: 'Calendar test');
    await _openStatsTab(tester);

    final todayTooltip =
        '${DateFormat.MMMd().format(DateTime.now())}: Happy';
    expect(find.byTooltip(todayTooltip), findsOneWidget);

    await tester.tap(find.byTooltip(todayTooltip));
    await tester.pumpAndSettle();

    expect(
        find.text(DateFormat('EEEE, MMMM d').format(DateTime.now())),
        findsOneWidget);
    expect(find.text('1 check-in that day'), findsOneWidget);
    expect(find.text('Calendar test'), findsOneWidget);
    expect(find.textContaining('Happy ·'), findsWidgets);
  });

  testWidgets('navigates between months', (WidgetTester tester) async {
    await _pumpAndLogToday(tester);
    await _openStatsTab(tester);

    final currentLabel = DateFormat('MMMM yyyy').format(DateTime.now());
    final previousLabel = DateFormat('MMMM yyyy')
        .format(DateTime(DateTime.now().year, DateTime.now().month - 1, 1));
    final todayTooltip =
        '${DateFormat.MMMd().format(DateTime.now())}: Happy';

    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();

    expect(find.text(previousLabel), findsOneWidget);
    expect(find.text(currentLabel), findsNothing);
    expect(find.byTooltip(todayTooltip), findsNothing);
    expect(_navButton(tester, 'Next month').onPressed, isNotNull);

    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text(currentLabel), findsOneWidget);
    expect(find.byTooltip(todayTooltip), findsOneWidget);
  });
}