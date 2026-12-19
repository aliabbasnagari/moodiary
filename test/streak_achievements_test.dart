import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:moodiary/main.dart';
import 'package:moodiary/models/goal.dart';
import 'package:moodiary/models/mood.dart';
import 'package:moodiary/models/mood_entry_serializers.dart';
import 'package:moodiary/widgets/streak_achievements_card.dart';

Future<void> _logMood(WidgetTester tester, {Mood mood = Mood.happy}) async {
  // The logging sheet is tall; expand the viewport so the save button is
  // visible without scrolling (dragging on DraggableScrollableSheet is
  // unreliable in tests).
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.tap(find.text(mood.label));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Log ${mood.label}'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _openStatsTab(WidgetTester tester) async {
  await tester.tap(find.text('Journal'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Stats'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('streak card shows the hero and celebrates a new unlock',
      (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    await _logMood(tester);
    await _openStatsTab(tester);

    expect(find.byType(StreakAchievementsCard), findsOneWidget);
    expect(find.text('Streak & Achievements'), findsOneWidget);
    expect(find.text('1 day in a row'), findsOneWidget);
    expect(find.text('New achievement: First Steps'), findsOneWidget);

    // Regression guards: other Stats-tab tests assert these phrases appear
    // exactly once — the new card must never add a second match.
    expect(find.textContaining('-day streak'), findsOneWidget);
    expect(find.textContaining('moods logged'), findsOneWidget);

    await tester.ensureVisible(find.text('Celebrate'));
    await tester.tap(find.text('Celebrate'));
    await tester.pumpAndSettle();

    expect(find.text('New achievement: First Steps'), findsNothing);
  });

  testWidgets('tapping a locked badge opens its detail sheet with progress',
      (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();

    await _logMood(tester);
    await _openStatsTab(tester);

    await tester.ensureVisible(find.text('Settled In'));
    await tester.tap(find.text('Settled In'));
    await tester.pumpAndSettle();

    expect(find.text('Log 25 moods in total.'), findsOneWidget);
    expect(find.text('Silver achievement'), findsOneWidget);
    expect(find.text('1 / 25 · 24 to go'), findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Log 25 moods in total.'), findsNothing);
  });

  testWidgets('streak hero shows the freeze chip for covered days',
      (tester) async {
    final now = DateTime.now();
    DateTime day(int offset) =>
        DateTime(now.year, now.month, now.day + offset, 8);

    // Weekly target 1 covers the gap at day(-2); the run continues.
    SharedPreferences.setMockInitialValues({
      'mood_goal_v1': const Goal(weeklyTarget: 1).encode(),
      'mood_entries_v1': MoodEntrySerializers.encode([
        MoodEntry(mood: Mood.happy, loggedAt: day(0)),
        MoodEntry(mood: Mood.happy, loggedAt: day(-1)),
        MoodEntry(mood: Mood.happy, loggedAt: day(-3)),
      ]),
    });

    await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
    await tester.pumpAndSettle();
    await _openStatsTab(tester);

    expect(find.textContaining('covered'), findsOneWidget);
    expect(find.byIcon(Icons.ac_unit), findsOneWidget);
  });
}