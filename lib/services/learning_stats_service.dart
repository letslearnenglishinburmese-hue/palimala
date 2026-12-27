import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SrsWordState {
  final int intervalDays;
  final int repetitions;
  final String nextReviewDate; // YYYY-MM-DD

  const SrsWordState({
    required this.intervalDays,
    required this.repetitions,
    required this.nextReviewDate,
  });

  factory SrsWordState.fromJson(Map<String, dynamic> json) {
    return SrsWordState(
      intervalDays: (json['intervalDays'] as num?)?.toInt() ?? 0,
      repetitions: (json['repetitions'] as num?)?.toInt() ?? 0,
      nextReviewDate: (json['nextReviewDate'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'intervalDays': intervalDays,
        'repetitions': repetitions,
        'nextReviewDate': nextReviewDate,
      };
}

class AchievementBadge {
  final String id;
  final String titleMm;
  final String titleEn;
  final String descriptionMm;
  final String descriptionEn;
  final String iconEmoji;
  final bool unlocked;
  final double progress; // 0.0..1.0

  const AchievementBadge({
    required this.id,
    required this.titleMm,
    required this.titleEn,
    required this.descriptionMm,
    required this.descriptionEn,
    required this.iconEmoji,
    required this.unlocked,
    this.progress = 0.0,
  });
}

class LearningStats {
  final int streakDays;
  final int masteredWordsCount;
  final int quizTotalAnswered;
  final int quizTotalCorrect;
  final int dailyGoal;
  final int todayWordsCount;
  final int dueWordsCount;
  final int wrongWordsCount;
  final String chatPaliLevel;

  const LearningStats({
    required this.streakDays,
    required this.masteredWordsCount,
    required this.quizTotalAnswered,
    required this.quizTotalCorrect,
    this.dailyGoal = 10,
    this.todayWordsCount = 0,
    this.dueWordsCount = 0,
    this.wrongWordsCount = 0,
    this.chatPaliLevel = 'vidu',
  });

  int get quizAccuracyPercent {
    if (quizTotalAnswered == 0) return 0;
    return ((quizTotalCorrect / quizTotalAnswered) * 100).round();
  }

  double get dailyGoalProgress {
    if (dailyGoal <= 0) return 0;
    return (todayWordsCount / dailyGoal).clamp(0.0, 1.0);
  }

  static double _avgProgress(List<double> parts) {
    if (parts.isEmpty) return 0.0;
    var sum = 0.0;
    for (final p in parts) {
      sum += p.clamp(0.0, 1.0);
    }
    return (sum / parts.length).clamp(0.0, 1.0);
  }

  List<AchievementBadge> get badges {
    final normalizedLevel = chatPaliLevel.trim().toLowerCase();
    final isChatMahapandita =
        normalizedLevel == 'mahapandita' ||
        normalizedLevel == 'aggamahapandita' ||
        normalizedLevel == 'advanced';
    final isChatAggamahapandita = normalizedLevel == 'aggamahapandita';

    final viduUnlocked = masteredWordsCount >= 10 || quizTotalAnswered >= 5;
    final viduProgress = viduUnlocked
        ? 1.0
        : (masteredWordsCount / 10.0)
              .clamp(0.0, 1.0)
              .compareTo((quizTotalAnswered / 5.0).clamp(0.0, 1.0)) >=
            0
        ? (masteredWordsCount / 10.0).clamp(0.0, 1.0)
        : (quizTotalAnswered / 5.0).clamp(0.0, 1.0);

    final mahaviduUnlocked =
        masteredWordsCount >= 30 &&
        quizTotalAnswered >= 20 &&
        quizAccuracyPercent >= 70;
    final mahaviduProgress = mahaviduUnlocked
        ? 1.0
        : _avgProgress([
            masteredWordsCount / 30.0,
            quizTotalAnswered / 20.0,
            quizAccuracyPercent / 70.0,
          ]);

    final aggamahaviduUnlocked =
        masteredWordsCount >= 75 &&
        quizTotalAnswered >= 40 &&
        quizAccuracyPercent >= 75 &&
        streakDays >= 3;
    final aggamahaviduProgress = aggamahaviduUnlocked
        ? 1.0
        : _avgProgress([
            masteredWordsCount / 75.0,
            quizTotalAnswered / 40.0,
            quizAccuracyPercent / 75.0,
            streakDays / 3.0,
          ]);

    final panditaUnlocked =
        masteredWordsCount >= 150 &&
        quizTotalAnswered >= 70 &&
        quizAccuracyPercent >= 80 &&
        streakDays >= 7;
    final panditaProgress = panditaUnlocked
        ? 1.0
        : _avgProgress([
            masteredWordsCount / 150.0,
            quizTotalAnswered / 70.0,
            quizAccuracyPercent / 80.0,
            streakDays / 7.0,
          ]);

    final mahapanditaUnlocked =
        isChatMahapandita ||
        (masteredWordsCount >= 250 &&
            quizTotalAnswered >= 100 &&
            quizAccuracyPercent >= 85);
    final mahapanditaProgress = mahapanditaUnlocked
        ? 1.0
        : _avgProgress([
            masteredWordsCount / 250.0,
            quizTotalAnswered / 100.0,
            quizAccuracyPercent / 85.0,
          ]);

    final aggamahapanditaUnlocked =
        isChatAggamahapandita ||
        (masteredWordsCount >= 400 &&
            quizTotalAnswered >= 150 &&
            quizAccuracyPercent >= 90 &&
            streakDays >= 14);
    final aggamahapanditaProgress = aggamahapanditaUnlocked
        ? 1.0
        : _avgProgress([
            masteredWordsCount / 400.0,
            quizTotalAnswered / 150.0,
            quizAccuracyPercent / 90.0,
            streakDays / 14.0,
          ]);

    return [
      AchievementBadge(
        id: 'vidu',
        titleMm: 'ဝိဒူ',
        titleEn: 'Vidū',
        descriptionMm: 'ဝေါဟာရ ၁၀ လုံး ကျက်မှတ်ခြင်း (သို့) Quiz ၅ ပုဒ် ဖြေဆိုခြင်း',
        descriptionEn: 'Master 10 words or answer 5 quiz questions',
        iconEmoji: '🌿',
        unlocked: viduUnlocked,
        progress: viduProgress,
      ),
      AchievementBadge(
        id: 'mahavidu',
        titleMm: 'မဟာဝိဒူ',
        titleEn: 'Mahāvidū',
        descriptionMm: 'ဝေါဟာရ ၃၀ လုံး + Quiz ၂၀ ပုဒ် (တိကျမှု ၇၀%+)',
        descriptionEn: '30 mastered words + 20 quiz answers (70%+ accuracy)',
        iconEmoji: '📘',
        unlocked: mahaviduUnlocked,
        progress: mahaviduProgress,
      ),
      AchievementBadge(
        id: 'aggamahavidu',
        titleMm: 'အဂ္ဂမဟာဝိဒူ',
        titleEn: 'Aggamahāvidū',
        descriptionMm: 'ဝေါဟာရ ၇၅ လုံး + Quiz ၄၀ ပုဒ် (၇၅%+) + ၃ ရက်ဆက်',
        descriptionEn: '75 words + 40 quizzes (75%+) + 3-day streak',
        iconEmoji: '🎓',
        unlocked: aggamahaviduUnlocked,
        progress: aggamahaviduProgress,
      ),
      AchievementBadge(
        id: 'pandita',
        titleMm: 'ပဏ္ဍိတ',
        titleEn: 'Paṇḍita',
        descriptionMm: 'ဝေါဟာရ ၁၅၀ လုံး + Quiz ၇၀ ပုဒ် (၈၀%+) + ၇ ရက်ဆက်',
        descriptionEn: '150 words + 70 quizzes (80%+) + 7-day streak',
        iconEmoji: '🔮',
        unlocked: panditaUnlocked,
        progress: panditaProgress,
      ),
      AchievementBadge(
        id: 'mahapandita',
        titleMm: 'မဟာပဏ္ဍိတ',
        titleEn: 'Mahāpaṇḍita',
        descriptionMm: 'ဝေါဟာရ ၂၅၀ + Quiz ၁၀၀ (၈၅%+) သို့မဟုတ် Chat မဟာပဏ္ဍိတအဆင့်',
        descriptionEn: '250 words + 100 quizzes (85%+) or Chat Mahāpaṇḍita rank',
        iconEmoji: '🏅',
        unlocked: mahapanditaUnlocked,
        progress: mahapanditaProgress,
      ),
      AchievementBadge(
        id: 'aggamahapandita',
        titleMm: 'အဂ္ဂမဟာပဏ္ဍိတ',
        titleEn: 'Aggamahāpaṇḍita',
        descriptionMm:
            'ဝေါဟာရ ၄၀၀ + Quiz ၁၅၀ (၉၀%+) + ၁၄ ရက်ဆက် သို့မဟုတ် Chat အဂ္ဂမဟာပဏ္ဍိတအဆင့်',
        descriptionEn:
            '400 words + 150 quizzes (90%+) + 14-day streak or Chat Aggamahāpaṇḍita',
        iconEmoji: '👑',
        unlocked: aggamahapanditaUnlocked,
        progress: aggamahapanditaProgress,
      ),
    ];
  }
}

class LearningStatsService {
  static const _streakKey = 'pali_streak_count';
  static const _lastActiveDateKey = 'pali_last_active_date';
  static const _quizAnsweredKey = 'pali_quiz_total_answered';
  static const _quizCorrectKey = 'pali_quiz_total_correct';
  static const _masteredWordsKey = 'pali_mastered_words';
  static const _srsRecordsKey = 'pali_srs_records';
  static const _dailyGoalKey = 'pali_daily_goal';
  static const _todayDateKey = 'pali_today_date';
  static const _todayWordsCountKey = 'pali_today_words_count';
  static const _wrongWordsKey = 'pali_wrong_words_bank';

  static final ValueNotifier<int> statsRevision = ValueNotifier<int>(0);

  /// Formats date to 'YYYY-MM-DD'
  static String formatDate(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  static bool _isSameOrYesterday(String? savedKey, DateTime today) {
    if (savedKey == null || savedKey.isEmpty) return false;
    final todayStr = formatDate(today);
    final yesterdayStr = formatDate(today.subtract(const Duration(days: 1)));
    // Normalize unpadded legacy chat keys like `2026-12-5` to `2026-12-05`.
    final parts = savedKey.split('-');
    final normalized = parts.length == 3
        ? '${parts[0]}-${parts[1].padLeft(2, '0')}-${parts[2].padLeft(2, '0')}'
        : savedKey;
    return normalized == todayStr || normalized == yesterdayStr;
  }

  /// Normalizes a stored date key (e.g. `2026-12-5`) into `YYYY-MM-DD`.
  static String? _normalizeDateKey(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final parts = raw.split('-');
    if (parts.length != 3) return raw;
    return '${parts[0]}-${parts[1].padLeft(2, '0')}-${parts[2].padLeft(2, '0')}';
  }

  /// Computes the active unified streak across both local learning and chat.
  static int computeActiveUnifiedStreak(
    SharedPreferences prefs, {
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    final learnDate = _normalizeDateKey(prefs.getString(_lastActiveDateKey));
    final learnStreak = _isSameOrYesterday(learnDate, today)
        ? (prefs.getInt(_streakKey) ?? 0)
        : 0;
    final chatDate = _normalizeDateKey(
      prefs.getString('pali_chat_last_active_day'),
    );
    final chatStreak = _isSameOrYesterday(chatDate, today)
        ? (prefs.getInt('pali_chat_streak_days') ?? 0)
        : 0;
    return learnStreak >= chatStreak ? learnStreak : chatStreak;
  }

  /// Records learning or chat activity today and keeps both streak stores synced.
  static Future<int> recordDailyActive({DateTime? now}) async {
    final prefs = await SharedPreferences.getInstance();
    final today = now ?? DateTime.now();
    final todayStr = formatDate(today);
    final yesterdayStr = formatDate(today.subtract(const Duration(days: 1)));

    final learnDate = _normalizeDateKey(prefs.getString(_lastActiveDateKey));
    final chatDate = _normalizeDateKey(
      prefs.getString('pali_chat_last_active_day'),
    );
    final alreadyToday = learnDate == todayStr || chatDate == todayStr;
    final baseStreak = computeActiveUnifiedStreak(prefs, now: today);

    int nextStreak;
    if (alreadyToday) {
      nextStreak = baseStreak > 0 ? baseStreak : 1;
    } else if (learnDate == yesterdayStr || chatDate == yesterdayStr) {
      nextStreak = baseStreak + 1;
    } else {
      nextStreak = 1;
    }

    final changed =
        prefs.getInt(_streakKey) != nextStreak ||
        learnDate != todayStr ||
        prefs.getInt('pali_chat_streak_days') != nextStreak ||
        chatDate != todayStr;

    await prefs.setInt(_streakKey, nextStreak);
    await prefs.setString(_lastActiveDateKey, todayStr);
    await prefs.setInt('pali_chat_streak_days', nextStreak);
    await prefs.setString('pali_chat_last_active_day', todayStr);
    if (changed) {
      statsRevision.value++;
    }
    return nextStreak;
  }

  static Future<void> _incrementTodayWords(
    SharedPreferences prefs,
    int count, {
    DateTime? now,
  }) async {
    final todayStr = formatDate(now ?? DateTime.now());
    final savedDate = prefs.getString(_todayDateKey);
    final currentCount =
        savedDate == todayStr ? (prefs.getInt(_todayWordsCountKey) ?? 0) : 0;
    await prefs.setString(_todayDateKey, todayStr);
    await prefs.setInt(_todayWordsCountKey, currentCount + count);
  }

  static Future<void> setDailyGoal(int goal) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_dailyGoalKey, goal.clamp(1, 200));
    statsRevision.value++;
  }

  /// Records a completed quiz session
  static Future<void> recordQuizResult({
    required int total,
    required int correct,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final currentAnswered = prefs.getInt(_quizAnsweredKey) ?? 0;
    final currentCorrect = prefs.getInt(_quizCorrectKey) ?? 0;

    await prefs.setInt(_quizAnsweredKey, currentAnswered + total);
    await prefs.setInt(_quizCorrectKey, currentCorrect + correct);
    await _incrementTodayWords(prefs, total);
    await recordDailyActive();
    statsRevision.value++;
  }

  /// Marks a word as mastered (e.g. from Flashcard SRS or Quiz)
  static Future<void> markWordLearned(
    String paliRoman, {
    required bool mastered,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final masteredList = prefs.getStringList(_masteredWordsKey) ?? [];
    final masteredSet = masteredList.toSet();

    if (mastered) {
      masteredSet.add(paliRoman);
    } else {
      masteredSet.remove(paliRoman);
    }

    await prefs.setStringList(_masteredWordsKey, masteredSet.toList());
    await recordDailyActive();
    statsRevision.value++;
  }

  static Map<String, SrsWordState> _decodeSrsRecords(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return {};
      return {
        for (final entry in decoded.entries)
          if (entry.value is Map<String, dynamic>)
            entry.key: SrsWordState.fromJson(
              entry.value as Map<String, dynamic>,
            ),
      };
    } catch (_) {
      return {};
    }
  }

  /// Schedules the next spaced-repetition review date for [paliRoman]
  /// based on [level] ('again', 'hard', 'easy').
  static Future<SrsWordState> recordSrsReview(
    String paliRoman,
    String level, {
    DateTime? now,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final today = now ?? DateTime.now();
    final todayStr = formatDate(today);
    final records = _decodeSrsRecords(prefs.getString(_srsRecordsKey));
    final prev = records[paliRoman];

    late final int nextInterval;
    late final int nextReps;
    if (level == 'again') {
      nextInterval = 0;
      nextReps = 0;
    } else if (level == 'hard') {
      nextInterval = (prev?.intervalDays ?? 0) == 0 ? 1 : prev!.intervalDays;
      nextReps = prev?.repetitions ?? 0;
    } else {
      // 'easy': 1 -> 3 -> 7 -> 14 -> ...
      final reps = prev?.repetitions ?? 0;
      if (reps == 0) {
        nextInterval = 1;
      } else if (reps == 1) {
        nextInterval = 3;
      } else if (reps == 2) {
        nextInterval = 7;
      } else {
        nextInterval = ((prev?.intervalDays ?? 7) * 2).clamp(7, 180);
      }
      nextReps = reps + 1;
    }

    final nextDateStr =
        formatDate(today.add(Duration(days: nextInterval)));
    final updated = SrsWordState(
      intervalDays: nextInterval,
      repetitions: nextReps,
      nextReviewDate: nextDateStr,
    );
    records[paliRoman] = updated;

    await prefs.setString(
      _srsRecordsKey,
      jsonEncode({
        for (final e in records.entries) e.key: e.value.toJson(),
      }),
    );

    final masteredList = prefs.getStringList(_masteredWordsKey) ?? [];
    final masteredSet = masteredList.toSet();
    if (level == 'easy') {
      masteredSet.add(paliRoman);
    } else if (level == 'again') {
      masteredSet.remove(paliRoman);
    }
    await prefs.setStringList(_masteredWordsKey, masteredSet.toList());
    await _incrementTodayWords(prefs, 1, now: today);
    if (lastActiveNeedsUpdate(prefs, todayStr)) {
      await recordDailyActive(now: today);
    }
    statsRevision.value++;
    return updated;
  }

  static bool lastActiveNeedsUpdate(SharedPreferences prefs, String todayStr) {
    return prefs.getString(_lastActiveDateKey) != todayStr;
  }

  /// Records a word (`paliRoman`) answered incorrectly so the learner can drill it later.
  static Future<void> recordWrongWord(String wordKey) async {
    final clean = wordKey.trim();
    if (clean.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final list = (prefs.getStringList(_wrongWordsKey) ?? const <String>[])
        .toSet();
    if (list.add(clean)) {
      await prefs.setStringList(_wrongWordsKey, list.toList());
      statsRevision.value++;
    }
  }

  /// Removes a word (`paliRoman`) from the mistake bank once answered correctly.
  static Future<void> removeWrongWord(String wordKey) async {
    final clean = wordKey.trim();
    if (clean.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final list = (prefs.getStringList(_wrongWordsKey) ?? const <String>[])
        .toSet();
    if (list.remove(clean)) {
      await prefs.setStringList(_wrongWordsKey, list.toList());
      statsRevision.value++;
    }
  }

  /// Returns all word keys (`paliRoman`) currently saved in the mistake review bank.
  static Future<Set<String>> getWrongWordKeys() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_wrongWordsKey) ?? const <String>[]).toSet();
  }

  /// Returns all word keys (`paliRoman`) that the learner has mastered.
  static Future<Set<String>> getMasteredWordKeys() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_masteredWordsKey) ?? const <String>[]).toSet();
  }

  /// Returns all word keys (`paliRoman`) whose scheduled review date is today or earlier.
  static Future<Set<String>> getDueWordKeys({DateTime? now}) async {
    final prefs = await SharedPreferences.getInstance();
    final todayStr = formatDate(now ?? DateTime.now());
    final records = _decodeSrsRecords(prefs.getString(_srsRecordsKey));
    return {
      for (final entry in records.entries)
        if (entry.value.nextReviewDate.compareTo(todayStr) <= 0) entry.key,
    };
  }

  /// Returns current learning statistics snapshot
  static Future<LearningStats> getStats({DateTime? now}) async {
    final prefs = await SharedPreferences.getInstance();
    final today = now ?? DateTime.now();
    final todayStr = formatDate(today);
    final streak = computeActiveUnifiedStreak(prefs, now: today);

    final masteredList = prefs.getStringList(_masteredWordsKey) ?? [];
    final answered = prefs.getInt(_quizAnsweredKey) ?? 0;
    final correct = prefs.getInt(_quizCorrectKey) ?? 0;
    final dailyGoal = prefs.getInt(_dailyGoalKey) ?? 10;
    final savedTodayDate = prefs.getString(_todayDateKey);
    final todayWords = savedTodayDate == todayStr
        ? (prefs.getInt(_todayWordsCountKey) ?? 0)
        : 0;
    final records = _decodeSrsRecords(prefs.getString(_srsRecordsKey));
    final dueCount = records.values
        .where((r) => r.nextReviewDate.compareTo(todayStr) <= 0)
        .length;

    final wrongList = prefs.getStringList(_wrongWordsKey) ?? const <String>[];
    final chatLevel = prefs.getString('pali_chat_level') ?? 'vidu';

    return LearningStats(
      streakDays: streak,
      masteredWordsCount: masteredList.length,
      quizTotalAnswered: answered,
      quizTotalCorrect: correct,
      dailyGoal: dailyGoal,
      todayWordsCount: todayWords,
      dueWordsCount: dueCount,
      wrongWordsCount: wrongList.length,
      chatPaliLevel: chatLevel,
    );
  }
}
