import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Local persistence for Guided Pāḷi Grammar Course completion & quiz scores.
class GrammarCourseProgress {
  static const String _completedKey = 'grammar_course_completed_lessons_v1';
  static const String _scoresKey = 'grammar_course_quiz_scores_v1';

  final Set<String> completedLessonIds;
  final Map<String, int> bestQuizScores;

  const GrammarCourseProgress({
    this.completedLessonIds = const <String>{},
    this.bestQuizScores = const <String, int>{},
  });

  bool isCompleted(String lessonId) => completedLessonIds.contains(lessonId);

  int? bestScore(String lessonId) => bestQuizScores[lessonId];

  static Future<GrammarCourseProgress> load() async {
    final prefs = await SharedPreferences.getInstance();
    final completedList = prefs.getStringList(_completedKey) ?? const <String>[];
    final rawScores = prefs.getString(_scoresKey);
    final scores = <String, int>{};
    if (rawScores != null && rawScores.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawScores);
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            final value = entry.value;
            if (value is int) {
              scores[entry.key] = value;
            }
          }
        }
      } catch (_) {
        // Ignore corrupted score data and start fresh.
      }
    }
    return GrammarCourseProgress(
      completedLessonIds: completedList.toSet(),
      bestQuizScores: scores,
    );
  }

  static Future<GrammarCourseProgress> setCompleted(
    String lessonId,
    bool completed,
  ) async {
    final current = await load();
    final updated = Set<String>.from(current.completedLessonIds);
    if (completed) {
      updated.add(lessonId);
    } else {
      updated.remove(lessonId);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_completedKey, updated.toList());
    return GrammarCourseProgress(
      completedLessonIds: updated,
      bestQuizScores: current.bestQuizScores,
    );
  }

  static Future<GrammarCourseProgress> recordQuizResult({
    required String lessonId,
    required int score,
    required int total,
  }) async {
    final current = await load();
    final updatedCompleted = Set<String>.from(current.completedLessonIds);
    final updatedScores = Map<String, int>.from(current.bestQuizScores);

    final prevBest = updatedScores[lessonId] ?? -1;
    if (score > prevBest) {
      updatedScores[lessonId] = score;
    }
    // Mark lesson completed if user answered at least half correctly (or all for 1-2 Qs).
    if (total > 0 && score * 2 >= total) {
      updatedCompleted.add(lessonId);
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_completedKey, updatedCompleted.toList());
    await prefs.setString(_scoresKey, jsonEncode(updatedScores));

    return GrammarCourseProgress(
      completedLessonIds: updatedCompleted,
      bestQuizScores: updatedScores,
    );
  }
}
