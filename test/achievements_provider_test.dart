import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:moodiary/models/mood.dart';
import 'package:moodiary/state/achievements_provider.dart';
import 'package:moodiary/state/mood_entries_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('achievement providers', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('stats and progress derive from logged entries', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(celebratedAchievementsProvider.notifier).whenLoaded;

      container.read(moodEntriesProvider.notifier).addEntry(
            MoodEntry(mood: Mood.happy, loggedAt: DateTime.now()),
          );

      final stats = container.read(moodStatsProvider);
      expect(stats.totalEntries, 1);
      expect(stats.currentStreak, 1);

      final progress = container.read(achievementProgressProvider);
      expect(progress, hasLength(9));
      expect(
        progress.firstWhere((p) => p.achievement.id == 'first_steps').unlocked,
        isTrue,
      );
      expect(container.read(unlockedAchievementsProvider), {'first_steps'});
    });

    test('newly unlocked lists first_steps after the very first log', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(celebratedAchievementsProvider.notifier).whenLoaded;

      container.read(moodEntriesProvider.notifier).addEntry(
            MoodEntry(mood: Mood.good, loggedAt: DateTime.now()),
          );

      final newly = container.read(newlyUnlockedProvider);
      expect(newly.map((p) => p.achievement.id), ['first_steps']);
    });

    test('markCelebrated clears the banner state and persists the id',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(celebratedAchievementsProvider.notifier);
      await notifier.whenLoaded;

      container.read(moodEntriesProvider.notifier).addEntry(
            MoodEntry(mood: Mood.happy, loggedAt: DateTime.now()),
          );
      await notifier.markCelebrated(['first_steps']);

      expect(container.read(newlyUnlockedProvider), isEmpty);
      expect(container.read(celebratedAchievementsProvider).ids,
          {'first_steps'});

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('celebrated_achievements_v1'), 'first_steps');
    });

    test('markCelebrated ignores empty input', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(celebratedAchievementsProvider.notifier);
      await notifier.whenLoaded;

      await notifier.markCelebrated(const []);

      expect(container.read(celebratedAchievementsProvider).ids, isEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('celebrated_achievements_v1'), isNull);
    });

    test('celebrated ids survive an app restart', () async {
      final first = ProviderContainer();
      final firstNotifier =
          first.read(celebratedAchievementsProvider.notifier);
      await firstNotifier.whenLoaded;
      first
          .read(moodEntriesProvider.notifier)
          .addEntry(MoodEntry(mood: Mood.happy, loggedAt: DateTime.now()));
      // Let the 400ms debounced entries save flush.
      await Future<void>.delayed(const Duration(milliseconds: 600));
      await firstNotifier.markCelebrated(['first_steps']);
      first.dispose();

      final second = ProviderContainer();
      addTearDown(second.dispose);
      await second.read(moodEntriesProvider.notifier).load();
      await second
          .read(celebratedAchievementsProvider.notifier)
          .whenLoaded;

      expect(second.read(unlockedAchievementsProvider), contains('first_steps'));
      expect(second.read(newlyUnlockedProvider), isEmpty);
    });

    test('a malformed persisted value loads as empty without crashing',
        () async {
      SharedPreferences.setMockInitialValues({
        'celebrated_achievements_v1': '',
      });
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container
          .read(celebratedAchievementsProvider.notifier)
          .whenLoaded;

      expect(container.read(celebratedAchievementsProvider).ids, isEmpty);
      expect(container.read(celebratedAchievementsProvider).loaded, isTrue);
    });
  });
}