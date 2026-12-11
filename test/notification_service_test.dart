import 'package:flutter_test/flutter_test.dart';
import 'package:palimala/app_data.dart';
import 'package:palimala/services/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('NotificationService', () {
    test('persists and loads VocabNotificationPrefs', () async {
      const prefs = VocabNotificationPrefs(
        enabled: true,
        categoryIds: ['nouns', 'verbs'],
        contentMode: VocabNotiContentMode.wordWithTranslation,
        startMinutes: 9 * 60,
        endMinutes: 18 * 60,
        dailyCount: 4,
      );
      await NotificationService.savePrefs(prefs);
      final loaded = await NotificationService.loadPrefs();

      expect(loaded.enabled, isTrue);
      expect(loaded.categoryIds, ['nouns', 'verbs']);
      expect(loaded.contentMode, VocabNotiContentMode.wordWithTranslation);
      expect(loaded.startMinutes, 9 * 60);
      expect(loaded.endMinutes, 18 * 60);
      expect(loaded.dailyCount, 4);
    });

    test('computeDailySlots distributes reminders evenly across time window', () {
      expect(
        NotificationService.computeDailySlots(
          startMinutes: 8 * 60,
          endMinutes: 20 * 60,
          count: 3,
        ),
        [8 * 60, 14 * 60, 20 * 60],
      );
      expect(
        NotificationService.computeDailySlots(
          startMinutes: 10 * 60,
          endMinutes: 18 * 60,
          count: 1,
        ),
        [10 * 60],
      );
    });

    test('formatVocabMessage formats wordOnly, wordWithTranslation, and wordWithExample', () {
      final item = VocabItem(
        paliMm: 'ဗုဒ္ဓေါ',
        paliRoman: 'Buddho',
        translateMm: 'မြတ်စွာဘုရား',
        translateEn: 'The Buddha',
        example: ExampleSentence(
          paliMm: 'ဗုဒ္ဓေါ ဓမ္မံ ဒေသေတိ။',
          paliRoman: 'Buddho dhammaṃ deseti.',
          translateMm: 'မြတ်စွာဘုရားသည် တရားဟောတော်မူ၏။',
          translateEn: 'The Buddha teaches the Dhamma.',
        ),
      );

      final wordOnly = NotificationService.formatVocabMessage(
        item: item,
        mode: VocabNotiContentMode.wordOnly,
        isMyanmar: true,
      );
      expect(wordOnly.title, 'နေ့စဉ် ပါဠိဝေါဟာရ');
      expect(wordOnly.body, 'ဗုဒ္ဓေါ');

      final withMeaning = NotificationService.formatVocabMessage(
        item: item,
        mode: VocabNotiContentMode.wordWithTranslation,
        isMyanmar: true,
      );
      expect(withMeaning.title, 'ဗုဒ္ဓေါ');
      expect(withMeaning.body, 'မြတ်စွာဘုရား');

      final withExample = NotificationService.formatVocabMessage(
        item: item,
        mode: VocabNotiContentMode.wordWithExample,
        isMyanmar: false,
      );
      expect(withExample.title, 'Buddho — The Buddha');
      expect(withExample.body, contains('Buddho dhammaṃ deseti.'));
      expect(withExample.body, contains('The Buddha teaches the Dhamma.'));
    });

    test('collectCandidateVocab filters by selected categoryIds', () async {
      final categories = await AppDataRepository.loadBundled();
      final nounsOnly = NotificationService.collectCandidateVocab(
        categories: categories,
        selectedCategoryIds: ['nouns'],
      );
      final all = NotificationService.collectCandidateVocab(
        categories: categories,
        selectedCategoryIds: const [],
      );
      expect(nounsOnly, isNotEmpty);
      expect(all.length, greaterThan(nounsOnly.length));
    });
  });
}
