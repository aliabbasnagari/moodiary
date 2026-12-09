import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:moodiary/models/mood.dart';
import 'package:moodiary/state/forecast_accuracy_provider.dart';
import 'package:moodiary/state/mood_entries_provider.dart';
import 'package:moodiary/state/mood_forecast_provider.dart';

const _kPendingKey = 'forecast_pending_v1';

String _dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

Future<void> _seedPending(DateTime day, Mood predicted) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_kPendingKey, jsonEncode({
    'day': _dayKey(day),
    'predicted': predicted.name,
    'savedOnDay': _dayKey(day),
  }));
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('finalizes a pending forecast with the mood logged today', () async {
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    await _seedPending(yesterday, Mood.good);

    final container = ProviderContainer();
    addTearDown(container.dispose);

    // Let the accuracy notifier finish its initial load before use.
    container.read(forecastAccuracyProvider);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    container.read(moodEntriesProvider.notifier).log(Mood.happy, null);
    container.read(moodForecastProvider);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final snapshots = container.read(forecastAccuracyProvider);
    expect(snapshots, hasLength(1));
    expect(snapshots.single.day, _dayKey(yesterday));
    expect(snapshots.single.predicted, Mood.good);
    expect(snapshots.single.actual, Mood.happy);
    expect(snapshots.single.hit, isFalse);

    // The pending slot now holds today's forecast, ready to be scored
    // by the next day's first log.
    final prefs = await SharedPreferences.getInstance();
    final pending =
        jsonDecode(prefs.getString(_kPendingKey)!) as Map<String, dynamic>;
    expect(pending['day'], _dayKey(now));
  });

  test('does not finalize without a mood logged today', () async {
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    await _seedPending(yesterday, Mood.good);

    final container = ProviderContainer();
    addTearDown(container.dispose);

    container.read(forecastAccuracyProvider);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    container.read(moodForecastProvider);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(container.read(forecastAccuracyProvider), isEmpty);
    final prefs = await SharedPreferences.getInstance();
    final pending =
        jsonDecode(prefs.getString(_kPendingKey)!) as Map<String, dynamic>;
    expect(pending['day'], _dayKey(now));
  });

  test('scores a hit when the logged mood matches the prediction', () async {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    await _seedPending(yesterday, Mood.happy);

    final container = ProviderContainer();
    addTearDown(container.dispose);

    container.read(forecastAccuracyProvider);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    container.read(moodEntriesProvider.notifier).log(Mood.happy, null);
    container.read(moodForecastProvider);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final snapshots = container.read(forecastAccuracyProvider);
    expect(snapshots, hasLength(1));
    expect(snapshots.single.hit, isTrue);
    expect(container.read(forecastHitRateProvider), 1.0);
  });
}