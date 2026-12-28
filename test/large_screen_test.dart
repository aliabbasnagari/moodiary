import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:moodiary/main.dart';
import 'package:moodiary/models/mood.dart';
import 'package:moodiary/models/mood_entry_serializers.dart';
import 'package:moodiary/widgets/mood_calendar_heatmap.dart';
import 'package:moodiary/widgets/mood_trend_chart.dart';
import 'package:moodiary/widgets/today_card.dart';
import 'package:moodiary/widgets/trigger_insights_card.dart';
import 'package:moodiary/widgets/weekly_recap_card.dart';

void _useSurface(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> _pumpSeededApp(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({
    'mood_entries_v1': MoodEntrySerializers.encode([
      MoodEntry(mood: Mood.happy, loggedAt: DateTime.now()),
      MoodEntry(
        mood: Mood.good,
        loggedAt: DateTime.now().subtract(const Duration(days: 1)),
      ),
      MoodEntry(
        mood: Mood.neutral,
        loggedAt: DateTime.now().subtract(const Duration(days: 2)),
      ),
      MoodEntry(
        mood: Mood.happy,
        note: 'Felt focused today',
        loggedAt: DateTime.now().subtract(const Duration(days: 3)),
      ),
    ]),
  });
  await tester.pumpWidget(const ProviderScope(child: MoodiaryApp()));
  await tester.pumpAndSettle();
}

Future<void> _openStats(WidgetTester tester) async {
  await tester.tap(find.text('Journal'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Stats'));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('wide window: stats cards flow into two columns',
      (tester) async {
    _useSurface(tester, const Size(1200, 900));
    await _pumpSeededApp(tester);
    await _openStats(tester);

    final trend = tester.getRect(find.byType(MoodTrendChart));
    final heatmap = tester.getRect(find.byType(MoodCalendarHeatmap));
    final recap = tester.getRect(find.byType(WeeklyRecapCard));
    final triggers = tester.getRect(find.byType(TriggerInsightsCard));

    // First grid row: trend + heatmap side by side.
    expect(trend.top, closeTo(heatmap.top, 1.0));
    expect(heatmap.left, greaterThan(trend.left));
    // Second row starts below the first.
    expect(recap.top, closeTo(triggers.top, 1.0));
    expect(triggers.left, greaterThan(recap.left));
    expect(recap.top, greaterThan(trend.top));
  });

  testWidgets('phone-width window: stats cards stay in one column',
      (tester) async {
    await _pumpSeededApp(tester);
    await _openStats(tester);

    final trend = tester.getRect(find.byType(MoodTrendChart));
    final heatmap = tester.getRect(find.byType(MoodCalendarHeatmap));

    expect(heatmap.top, greaterThan(trend.top));
    expect(heatmap.left, closeTo(trend.left, 1.0));
  });

  testWidgets('foldable-width window keeps the single column',
      (tester) async {
    _useSurface(tester, const Size(820, 1180));
    await _pumpSeededApp(tester);
    await _openStats(tester);

    final trend = tester.getRect(find.byType(MoodTrendChart));
    final heatmap = tester.getRect(find.byType(MoodCalendarHeatmap));

    expect(heatmap.top, greaterThan(trend.top));
  });

  testWidgets('wide window: settings sections flow into two columns',
      (tester) async {
    _useSurface(tester, const Size(1200, 900));
    await _pumpSeededApp(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    final appearance = tester.getRect(find.text('Appearance'));
    final reminder = tester.getRect(find.text('Daily reminder'));
    final goal = tester.getRect(find.text('Logging goal'));
    final data = tester.getRect(find.text('Your data'));

    expect(appearance.top, closeTo(reminder.top, 1.0));
    expect(reminder.left, greaterThan(appearance.left));
    expect(goal.top, closeTo(data.top, 1.0));
    expect(goal.top, greaterThan(appearance.top));
  });

  testWidgets('wide window: reading columns stay capped and centered',
      (tester) async {
    _useSurface(tester, const Size(1200, 900));
    await _pumpSeededApp(tester);

    // The Log tab keeps the reading column inside the wide body.
    final today = tester.getRect(find.byType(TodayCard));
    expect(today.width, lessThanOrEqualTo(760.01));
    expect(today.left, closeTo((1200 - today.width) / 2, 2.0));

    // The journal entries list likewise.
    await tester.tap(find.text('Journal'));
    await tester.pumpAndSettle();
    final list = tester.getRect(find.byType(CustomScrollView));
    expect(list.width, lessThanOrEqualTo(760.01));
  });
}