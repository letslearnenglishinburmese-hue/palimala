import 'package:flutter_test/flutter_test.dart';
import 'package:palimala/services/learning_stats_service.dart';
import 'package:palimala/services/pali_chat_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('unifies learning and chat streaks including unpadded legacy chat keys', () async {
    SharedPreferences.setMockInitialValues({
      'pali_streak_count': 2,
      'pali_last_active_date': '2026-12-26',
      'pali_chat_streak_days': 7,
      'pali_chat_last_active_day': '2026-12-26',
    });

    final streak = await LearningStatsService.recordDailyActive(
      now: DateTime(2026, 12, 27),
    );
    expect(streak, 8);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('pali_streak_count'), 8);
    expect(prefs.getInt('pali_chat_streak_days'), 8);
    expect(prefs.getString('pali_last_active_date'), '2026-12-27');
    expect(prefs.getString('pali_chat_last_active_day'), '2026-12-27');

    // Calling again on the same day keeps streak steady.
    final sameDay = await LearningStatsService.recordDailyActive(
      now: DateTime(2026, 12, 27),
    );
    expect(sameDay, 8);
  });

  test('unifies stale streaks to zero when both stores missed yesterday', () async {
    SharedPreferences.setMockInitialValues({
      'pali_streak_count': 5,
      'pali_last_active_date': '2026-12-20',
      'pali_chat_streak_days': 9,
      'pali_chat_last_active_day': '2026-12-1',
    });

    final stats = await LearningStatsService.getStats(
      now: DateTime(2026, 12, 27),
    );
    expect(stats.streakDays, 0);

    final chatProgress = await PaliChatService.getStreakAndXp();
    expect(chatProgress.streakDays, 0);
  });
}
