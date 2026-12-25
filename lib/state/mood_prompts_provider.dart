import 'package:flutter_riverpod/flutter_riverpod.dart';

class MoodPrompt {
  final String question;
  final String category;

  const MoodPrompt({
    required this.question,
    required this.category,
  });
}

final promptsByMood = <MoodCategory, List<MoodPrompt>>{
  MoodCategory.happy: [
    const MoodPrompt(
      question: 'What made today a great day?',
      category: 'happy',
    ),
    const MoodPrompt(
      question: 'What are you most grateful for today?',
      category: 'happy',
    ),
    const MoodPrompt(
      question: 'What small joy did you notice today?',
      category: 'happy',
    ),
  ],
  MoodCategory.good: [
    const MoodPrompt(
      question: 'What was the highlight of your day?',
      category: 'good',
    ),
    const MoodPrompt(
      question: 'What went better than expected?',
      category: 'good',
    ),
    const MoodPrompt(
      question: 'Who made your day better?',
      category: 'good',
    ),
  ],
  MoodCategory.neutral: [
    const MoodPrompt(
      question: 'How would you describe your day in one word?',
      category: 'neutral',
    ),
    const MoodPrompt(
      question: 'What was your energy level today?',
      category: 'neutral',
    ),
    const MoodPrompt(
      question: 'Is there anything you want to change tomorrow?',
      category: 'neutral',
    ),
  ],
  MoodCategory.sad: [
    const MoodPrompt(
      question: 'What\'s weighing on your mind?',
      category: 'sad',
    ),
    const MoodPrompt(
      question: 'Is there something you need to let go of?',
      category: 'sad',
    ),
    const MoodPrompt(
      question: 'What would comfort you right now?',
      category: 'sad',
    ),
  ],
  MoodCategory.awful: [
    const MoodPrompt(
      question: 'What was the hardest part of your day?',
      category: 'awful',
    ),
    const MoodPrompt(
      question: 'What small thing helped you get through it?',
      category: 'awful',
    ),
    const MoodPrompt(
      question: 'What will you do differently tomorrow?',
      category: 'awful',
    ),
  ],
};

enum MoodCategory { happy, good, neutral, sad, awful }

final moodPromptProvider = StateProvider<MoodPrompt?>((ref) => null);

final weeklySummaryPromptProvider = Provider<MoodPrompt?>((ref) {
  final prompts = promptsByMood.values.expand((e) => e).toList();
  if (prompts.isEmpty) return null;
  return prompts.first;
});
