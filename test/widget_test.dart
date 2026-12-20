import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:moodiary/main.dart';
import 'package:moodiary/models/forecast_snapshot.dart';
import 'package:moodiary/models/mood.dart';
import 'package:moodiary/screens/mood_home_screen.dart';
import 'package:moodiary/screens/mood_journal_screen.dart';
import 'package:moodiary/state/forecast_accuracy_provider.dart';
import 'package:moodiary/state/onboarding_provider.dart';
import 'package:moodiary/widgets/journal_filter_bar.dart';
import 'package:moodiary/widgets/mood_entry_edit_dialog.dart';
import 'package:moodiary/widgets/mood_logging_sheet.dart';
import 'package:moodiary/widgets/mood_picker.dart';
import 'package:moodiary/widgets/mood_timeline.dart';
import 'package:moodiary/widgets/today_card.dart';
import 'package:moodiary/widgets/week_mood_strip.dart';

Future<void> _logMood(WidgetTester tester,
    {String note = '',
    bool withTrigger = false,
    Mood mood = Mood.happy}) async {
  // The logging sheet is tall; expand the viewport so the save button is
  // visible without scrolling (dragging on DraggableScrollableSheet is
  // unreliable in tests).
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  // Let the new viewport size lay out before the first tap: with stale
  // geometry the hit test can land on an already-open snackbar instead.
  await tester.pump();

  // Tap the face to open the logging sheet. Scoped to the picker because
  // after the first log the mood name also appears in the TodayCard.
  await tester.tap(find.descendant(
      of: find.byType(MoodPicker), matching: find.text(mood.label)));
  await tester.pumpAndSettle();

  // Select a trigger chip if requested (scoped to the sheet so it doesn't
  // match the "Sleep" chip that appears on the timeline after the first log).
  final sheet = find.byType(MoodLoggingSheet);
  if (withTrigger) {
    await tester.tap(find.descendant(of: sheet, matching: find.text('Sleep')));
    await tester.pump();
  }

  // Fill the note field (second TextField in the sheet) if provided.
  if (note.isNotEmpty) {
    await tester.enterText(
      find.descendant(of: sheet, matching: find.byType(TextField)).at(1),
      note,
    );
    await tester.pump();
  }

  // Tap the save button to log the mood.
  await tester.tap(find.text('Log ${mood.label}'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('logs a mood and shows it in the timeline',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    expect(find.text('How are you feeling?'), findsOneWidget);
    expect(find.text('No moods yet'), findsOneWidget);

    await _logMood(tester);

    // "Today" also appears in the TodayCard header, so scope this to the
    // timeline card itself.
    expect(
        find.descendant(
            of: find.byType(MoodTimeline), matching: find.text('Today')),
        findsOneWidget);
  });

  testWidgets('logs a mood with a note and displays it in timeline',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    await _logMood(tester, note: 'Had a great day!');

    // Verify the note is displayed in the timeline card. Scoped: the
    // TodayCard on the home screen shows the same note too.
    expect(
        find.descendant(
            of: find.byType(MoodTimeline),
            matching: find.text('Had a great day!')),
        findsOneWidget);
    expect(
        find.descendant(
            of: find.byType(MoodTimeline), matching: find.text('Today')),
        findsOneWidget);
  });

  testWidgets('logs a mood with triggers and shows them in timeline',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    await _logMood(tester, withTrigger: true);

    // Verify the trigger is displayed in the timeline card
    expect(find.text('Sleep'), findsOneWidget);
    expect(
        find.descendant(
            of: find.byType(MoodTimeline), matching: find.text('Today')),
        findsOneWidget);
  });

  testWidgets('edits a logged entry via the timeline',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    await _logMood(tester, note: 'Original note');

    // Open the edit dialog from the timeline card. The card's action row can
    // sit below the scroll fold (behind the bottom nav), so scroll it into
    // view first or the tap lands on the nav instead.
    await tester.ensureVisible(find.byTooltip('Edit entry'));
    await tester.pump();
    await tester.tap(find.byTooltip('Edit entry'));
    await tester.pump();

    // Change the note (scoped to the edit dialog).
    await tester.enterText(
      find.descendant(
          of: find.byType(MoodEntryEditDialog),
          matching: find.byType(TextField)),
      'Edited note',
    );
    await tester.pump();

    // Save
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
        find.descendant(
            of: find.byType(MoodTimeline), matching: find.text('Edited note')),
        findsOneWidget);
    expect(find.text('Original note'), findsNothing);
  });

  testWidgets('deletes a logged entry via the timeline',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    await _logMood(tester, note: 'To be deleted');
    expect(
        find.descendant(
            of: find.byType(MoodTimeline), matching: find.text('To be deleted')),
        findsOneWidget);

    // Trigger the delete confirmation (scrolled into view: the action row
    // can sit below the fold, behind the bottom nav).
    await tester.ensureVisible(find.byTooltip('Delete entry'));
    await tester.pump();
    await tester.tap(find.byTooltip('Delete entry'));
    await tester.pump();

    // Confirm deletion
    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('To be deleted'), findsNothing);
  });

  testWidgets('restores a deleted entry via the undo action',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    await _logMood(tester, note: 'Restored via undo');
    expect(
        find.descendant(
            of: find.byType(MoodTimeline),
            matching: find.text('Restored via undo')),
        findsOneWidget);

    // Scrolled into view: the action row can sit below the fold, behind
    // the bottom nav.
    await tester.ensureVisible(find.byTooltip('Delete entry'));
    await tester.pump();
    await tester.tap(find.byTooltip('Delete entry'));
    await tester.pump();
    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Restored via undo'), findsNothing);

    // Undo from the snackbar — settle first so it has finished sliding in
    // (mid-animation it sits below the viewport and the tap would miss).
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
        find.descendant(
            of: find.byType(MoodTimeline),
            matching: find.text('Restored via undo')),
        findsOneWidget);
  });

  testWidgets('copies a journal entry to the clipboard',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    await _logMood(tester, note: 'Copy me');

    // Switch to the Journal tab.
    await tester.tap(find.text('Journal'));
    await tester.pumpAndSettle();

    // Tap the copy action on the entry card.
    await tester.tap(find.byTooltip('Copy entry'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Entry copied to clipboard'), findsOneWidget);
  });

  testWidgets('deletes an entry from the edit dialog',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    await _logMood(tester, note: 'Delete from dialog');

    // Open the edit dialog from the timeline card (scrolled into view: the
    // action row can sit below the fold, behind the bottom nav).
    await tester.ensureVisible(find.byTooltip('Edit entry'));
    await tester.pump();
    await tester.tap(find.byTooltip('Edit entry'));
    await tester.pump();

    // Delete from the dialog's action row.
    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Delete from dialog'), findsNothing);
    expect(find.text('Entry deleted'), findsOneWidget);
  });

  testWidgets(
      'shows a context-appropriate empty state on the timeline tab',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    // Switch to the Timeline tab while no moods are logged.
    await tester.tap(find.text('Timeline'));
    await tester.pumpAndSettle();

    expect(find.text('No moods yet'), findsWidgets);
    expect(
        find.text('Log a mood from the Log tab to see it here'),
        findsOneWidget);
  });

  testWidgets('shows goal progress and nudge banner on the log tab',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    // Before logging: the nudge banner is visible, goal is at 0 of 1.
    expect(find.text('Thinking of you'), findsOneWidget);
    expect(find.text('Daily goal'), findsOneWidget);

    // Log a mood — the nudge should disappear and the goal should be met.
    await _logMood(tester);
    expect(find.text('Thinking of you'), findsNothing);
    expect(find.text('Goal reached!'), findsOneWidget);
  });

  testWidgets('shows mood forecast on the log tab',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    // Log a mood so the forecast has data to work with.
    await _logMood(tester, note: 'Forecast test');

    // The forecast card should now show a concrete label.
    expect(find.text('Today\'s forecast'), findsOneWidget);
    expect(find.text('Trending up'), findsOneWidget);
  });

  testWidgets('shows forecast accuracy card on the log tab',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    // Log a mood so the forecast (and accuracy tracker) have data.
    await _logMood(tester, note: 'Accuracy test');

    // A snapshot only finalizes once a forecast from a *previous* day can
    // be compared against today's log, so a fresh install shows the card's
    // empty-state placeholder rather than the accuracy heading.
    expect(find.textContaining('start tracking forecast accuracy'),
        findsOneWidget);
    // The placeholder (and the forecast card) mention "forecast".
    expect(find.textContaining('forecast'), findsWidgets);
  });

  testWidgets('shows forecast accuracy with seeded snapshots',
      (WidgetTester tester) async {
    String dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    final twoDaysAgo = now.subtract(const Duration(days: 2));

    // Snapshots are stored newest-first: a hit yesterday, a miss before it.
    final seeded = [
      ForecastSnapshot(
        day: dayKey(yesterday),
        predicted: Mood.happy,
        actual: Mood.happy,
        hit: true,
      ),
      ForecastSnapshot(
        day: dayKey(twoDaysAgo),
        predicted: Mood.good,
        actual: Mood.sad,
        hit: false,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          forecastAccuracyProvider
              .overrideWith((ref) => ForecastAccuracyNotifier(
                    initialSnapshots: seeded,
                  )),
        ],
        child: const MoodiaryApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Forecast accuracy'), findsOneWidget);
    expect(find.text('50% right'), findsOneWidget);
    expect(find.textContaining('Based on 2 forecasts'), findsOneWidget);
    expect(find.textContaining('last 1 in a row correct'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.byIcon(Icons.cancel), findsOneWidget);
    expect(find.textContaining('start tracking forecast accuracy'),
        findsNothing);
  });

  testWidgets('shows highlights card in the journal tab',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    // Log a mood so highlights have data.
    await _logMood(tester, note: 'Highlight test', withTrigger: true);

    // Switch to the Journal tab, then the Stats sub-tab.
    await tester.tap(find.text('Journal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stats'));
    await tester.pumpAndSettle();

    // The highlights card should appear with its heading.
    expect(find.text('Your Highlights'), findsOneWidget);
    expect(find.textContaining('-day streak'), findsOneWidget);
  });

  testWidgets('filters journal entries by mood',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    // Log one Happy and one Sad, each with a different note.
    await _logMood(tester, note: 'Happy note', withTrigger: true);
    await _logMood(tester,
        note: 'Sad note', withTrigger: true, mood: Mood.sad);

    // Switch to the Journal tab.
    await tester.tap(find.text('Journal'));
    await tester.pumpAndSettle();

    // Both notes visible initially.
    expect(find.text('Happy note'), findsOneWidget);
    expect(find.text('Sad note'), findsOneWidget);

    // Tap the "Sad" mood chip to filter (scoped to the filter bar so it
    // doesn't match the "Sad" label on the journal entry card).
    await tester.tap(find.descendant(
        of: find.byType(JournalFilterBar), matching: find.text('Sad')));
    await tester.pumpAndSettle();

    // Only the Sad entry should remain.
    expect(find.text('Happy note'), findsNothing);
    expect(find.text('Sad note'), findsOneWidget);

    // Clear all.
    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();

    expect(find.text('Happy note'), findsOneWidget);
    expect(find.text('Sad note'), findsOneWidget);
  });

  testWidgets('shows mood recovery patterns in the journal tab',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    // Log 5 moods with a trigger so transitions are computable.
    for (int i = 0; i < 5; i++) {
      await _logMood(tester, note: 'Recov $i', withTrigger: true);
    }

    // Switch to the Journal tab, then the Stats sub-tab.
    await tester.tap(find.text('Journal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stats'));
    await tester.pumpAndSettle();

    // The recovery card should appear with its heading.
    expect(find.text('Mood Recovery Patterns'), findsOneWidget);
  });

  testWidgets('shows trigger insights in the journal tab',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    // Log 3 Happy days tagged with Sleep and 2 untagged Awful days so a
    // real pattern emerges: Sleep days are happier than the overall average.
    for (int i = 0; i < 3; i++) {
      await _logMood(tester, note: 'Recap $i', withTrigger: true);
    }
    await _logMood(tester, note: 'Rough one', mood: Mood.awful);
    await _logMood(tester, note: 'Rough two', mood: Mood.awful);

    // Switch to the Journal tab, then the Stats sub-tab.
    await tester.tap(find.text('Journal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stats'));
    await tester.pumpAndSettle();

    // The insights card should surface the Sleep pattern.
    expect(find.text('Your Patterns'), findsOneWidget);
    expect(find.textContaining('Days with Sleep lift your mood'),
        findsOneWidget);
  });

  testWidgets('shows weekly recap in the journal tab',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    // Log a mood with a trigger so the recap has data to show.
    await _logMood(tester, note: 'Recap test', withTrigger: true);

    // Switch to the Journal tab, then the Stats sub-tab.
    await tester.tap(find.text('Journal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stats'));
    await tester.pumpAndSettle();

    // The recap card should appear with the week summary.
    expect(find.text('Your Week at a Glance'), findsOneWidget);
    expect(find.textContaining('moods logged'), findsOneWidget);
    // The trigger we tagged should surface in the recap.
    expect(find.text('Most logged trigger: Sleep'), findsOneWidget);
  });

  testWidgets('shows the 7-day mood strip on the timeline tab',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    // Log a mood so today's cell has color.
    await _logMood(tester, note: 'Strip test');

    // Switch to the Timeline tab.
    await tester.tap(find.text('Timeline'));
    await tester.pumpAndSettle();

    // The strip should render with its heading and today's mood.
    expect(find.text('This week'), findsOneWidget);
    expect(find.byType(WeekMoodStrip), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Tooltip && (widget.message ?? '').contains('Happy'),
      ),
      findsWidgets,
    );
  });

  testWidgets('shows the mood trend chart on the stats tab',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    // Log a single mood (only one day of data).
    await _logMood(tester, note: 'Trend test');

    // Switch to the Journal tab, then the Stats sub-tab.
    await tester.tap(find.text('Journal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stats'));
    await tester.pumpAndSettle();

    // The chart renders its heading and the not-enough-data message.
    expect(find.text('Mood trend'), findsOneWidget);
    expect(
      find.text(
          'Log moods on at least two different days to see your trend.'),
      findsOneWidget,
    );
  });

  testWidgets('shows what was logged today in the TodayCard',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    // Before logging, the card invites the user to log.
    expect(
      find.descendant(
        of: find.byType(TodayCard),
        matching: find.text('Not logged yet — tap a face below.'),
      ),
      findsOneWidget,
    );

    // After logging, the card shows the mood label and a "Logged at" line.
    await _logMood(tester);
    expect(
      find.descendant(
        of: find.byType(TodayCard),
        matching: find.text('Happy'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(TodayCard),
        matching: find.textContaining('Logged at'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('toggles dark mode from the app bar', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    final homeContext = tester.element(find.byType(MoodHomeScreen));
    expect(Theme.of(homeContext).brightness, Brightness.light);

    // Flip to dark.
    await tester.tap(find.byTooltip('Toggle dark mode'));
    await tester.pumpAndSettle();
    expect(Theme.of(homeContext).brightness, Brightness.dark);

    // Flip back to light.
    await tester.tap(find.byTooltip('Toggle dark mode'));
    await tester.pumpAndSettle();
    expect(Theme.of(homeContext).brightness, Brightness.light);
  });

  testWidgets('shows onboarding on first run and completes it',
      (WidgetTester tester) async {
    // Force the "not completed" state so the onboarding flow is shown.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          onboardingCompletedProvider.overrideWith((ref) => false),
        ],
        child: const MoodiaryApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Page one of the onboarding is visible.
    expect(find.text('Track how you feel'), findsOneWidget);

    // Advance to page two, then complete.
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Add the context'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('See your patterns'), findsOneWidget);

    // The personalization step, then complete.
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Make it yours'), findsOneWidget);

    await tester.tap(find.text('Start my diary'));
    await tester.pumpAndSettle();

    // The home screen is now showing.
    expect(find.text('How are you feeling?'), findsOneWidget);
  });

  testWidgets('offers to export the diary from the app bar',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    // With no entries yet, exporting is politely declined.
    await tester.tap(find.byTooltip('Export'));
    await tester.pumpAndSettle();
    expect(find.text('Log a mood first — nothing to export yet.'),
        findsOneWidget);

    // Log something, then open the export dialog.
    await _logMood(tester, note: 'Export me');
    await tester.tap(find.byTooltip('Export'));
    await tester.pumpAndSettle();
    expect(find.text('Export your diary'), findsOneWidget);

    // Choosing CSV closes the dialog.
    await tester.tap(find.text('Share as CSV'));
    await tester.pumpAndSettle();
    expect(find.text('Export your diary'), findsNothing);
  });

  testWidgets('opens the weekly report from the stats tab',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    await _logMood(tester, note: 'Weekly report test', withTrigger: true);

    // Journal -> Stats.
    await tester.tap(find.text('Journal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stats'));
    await tester.pumpAndSettle();

    // Open the report.
    await tester.tap(find.text('View weekly report'));
    await tester.pumpAndSettle();
    expect(find.text('Your week'), findsOneWidget);
    expect(find.text('Mood mix'), findsOneWidget);

    // Share action is present on the report.
    expect(find.byTooltip('Share this week'), findsOneWidget);
  });

  testWidgets('deletes an entry from the journal tab and undoes it',
      (WidgetTester tester) async {
    // Keep HapticFeedback (SystemChannels.platform) from reaching the
    // engine, so the confirm/undo paths run deterministically in tests.
    final binaryMessenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    binaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (MethodCall call) async => null);
    addTearDown(() {
      binaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    await _logMood(tester, note: 'Journal delete me');

    // Switch to the Journal tab (Entries sub-tab is the default).
    await tester.tap(find.text('Journal'));
    await tester.pumpAndSettle();

    // Delete from the journal card — scoped so it can't match the
    // timeline's "Delete entry" tooltip if that page is still cached.
    await tester.tap(find.descendant(
        of: find.byType(MoodJournalScreen),
        matching: find.byTooltip('Delete entry')));
    await tester.pump();

    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Journal delete me'), findsNothing);
    expect(find.text('Entry deleted'), findsOneWidget);

    // Undo from the snackbar restores the entry — settle first so the
    // snackbar has finished sliding in (mid-animation it sits below the
    // viewport and the tap would miss).
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Journal delete me'), findsOneWidget);
  });

  testWidgets('exports the diary as CSV and reports the clipboard fallback',
      (WidgetTester tester) async {
    // Fail the share sheet instantly and make Clipboard.setData succeed,
    // so ShareService deterministically lands on its clipboard fallback.
    const shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
    final binaryMessenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    binaryMessenger.setMockMethodCallHandler(shareChannel,
        (MethodCall call) async {
      throw PlatformException(code: 'unavailable');
    });
    binaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (MethodCall call) async => null);
    addTearDown(() {
      binaryMessenger.setMockMethodCallHandler(shareChannel, null);
      binaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    await _logMood(tester, note: 'CSV export me');

    await tester.tap(find.byTooltip('Export'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share as CSV'));
    await tester.pumpAndSettle();

    expect(find.text('Export your diary'), findsNothing);
    expect(find.text('Copied to clipboard'), findsOneWidget);
  });
}
