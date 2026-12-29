import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:palimala/app_data.dart';
import 'package:palimala/services/chat_local_store.dart';
import 'package:palimala/services/pali_sticker_service.dart';
import 'package:palimala/services/pali_word_family_service.dart';
import 'package:palimala/services/study_vault_service.dart';
import 'package:palimala/utils/pali_search_helper.dart';
import 'package:palimala/widgets/dhamma_chat_wallpaper.dart';
import 'package:palimala/widgets/reading_theme_bar.dart';
import 'package:palimala/widgets/responsive_two_pane.dart';
import 'package:palimala/widgets/shimmer_skeleton.dart';
import 'package:palimala/widgets/starred_messages_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('PaliSearchHelper', () {
    test('matches Roman Pāḷi diacritics from plain ASCII queries', () {
      expect(PaliSearchHelper.matches('Sādhu! Sādhu!', 'sadhu'), isTrue);
      expect(PaliSearchHelper.matches('Paññā', 'panna'), isTrue);
      expect(PaliSearchHelper.matches('Dhammaṃ', 'dhammam'), isTrue);
      expect(
        PaliSearchHelper.matchesAny(
          ['နမော ဗုဒ္ဓါယ', 'Namo Buddhāya', 'Homage to the Buddha'],
          'buddha homage',
        ),
        isTrue,
      );
      expect(PaliSearchHelper.matches('Mettāya', 'karuna'), isFalse);
    });
  });

  group('StudyVaultService', () {
    test('stores, updates, and deletes personal word notes', () async {
      await StudyVaultService.setNote('Gacchati', 'Derived from √gam');
      expect(await StudyVaultService.getNote('gacchati'), 'Derived from √gam');
      await StudyVaultService.setNote('gacchati', '   ');
      expect(await StudyVaultService.getNote('gacchati'), isEmpty);
    });

    test('manages custom study folders and word assignments', () async {
      final f = await StudyVaultService.createFolder('Dhammapada');
      expect(f.name, 'Dhammapada');
      final added = await StudyVaultService.toggleWordInFolder(f.id, 'Metta');
      expect(added, isTrue);
      expect(await StudyVaultService.getFolderIdsForWord('metta'), {f.id});
      await StudyVaultService.renameFolder(f.id, 'Exam Prep');
      final folders = await StudyVaultService.getFolders();
      expect(folders.first.name, 'Exam Prep');
      final removed = await StudyVaultService.toggleWordInFolder(f.id, 'metta');
      expect(removed, isFalse);
      await StudyVaultService.deleteFolder(f.id);
      expect(await StudyVaultService.getFolders(), isEmpty);
    });

    test('tracks recent and weak words accurately', () async {
      await StudyVaultService.recordRecentlyViewed('Buddha');
      await StudyVaultService.recordRecentlyViewed('Dhamma');
      expect(await StudyVaultService.getRecentlyViewed(), ['dhamma', 'buddha']);

      await StudyVaultService.recordWeakWord('Sankhara');
      expect(await StudyVaultService.getWeakWords(), ['sankhara']);
      await StudyVaultService.clearWeakWord('sankhara');
      expect(await StudyVaultService.getWeakWords(), isEmpty);
    });
  });

  group('PaliWordFamilyService', () {
    test('finds words sharing a common prefixed Pāḷi stem', () {
      final target = VocabItem(
        paliMm: 'ဂစ္ဆတိ',
        paliRoman: 'gacchati',
        translateMm: 'သွားသည်',
        translateEn: 'goes',
      );
      final related = VocabItem(
        paliMm: 'အာဂစ္ဆတိ',
        paliRoman: 'āgacchati',
        translateMm: 'လာသည်',
        translateEn: 'comes',
      );
      final unrelated = VocabItem(
        paliMm: 'ပုပ္ဖံ',
        paliRoman: 'pupphaṃ',
        translateMm: 'ပန်း',
        translateEn: 'flower',
      );
      final cats = [
        MainCategory(
          id: 'verbs',
          titleMm: 'ကြိယာ',
          titleEn: 'Verbs',
          icon: Icons.book,
          subCategories: [
            SubCategory(
              titleMm: 'Test',
              titleEn: 'Test',
              vocabList: [target, related, unrelated],
            ),
          ],
        ),
      ];
      final family = PaliWordFamilyService.findRelatedWords(target, cats);
      expect(family.map((w) => w.paliRoman), contains('āgacchati'));
      expect(family.map((w) => w.paliRoman), isNot(contains('pupphaṃ')));
    });
  });

  group('ChatLocalStore', () {
    test('stars, lists, and unstars messages locally', () async {
      final msg = StarredChatMessage(
        messageId: 'm1',
        roomId: 'general',
        senderName: 'Indaka',
        text: 'Sādhu! Sādhu!',
        createdAtMs: 1000,
        starredAtMs: 2000,
      );
      expect(await ChatLocalStore.toggleStarMessage(msg), isTrue);
      expect((await ChatLocalStore.getStarredMessages()).length, 1);
      expect(await ChatLocalStore.toggleStarMessage(msg), isFalse);
      expect(await ChatLocalStore.getStarredMessages(), isEmpty);
    });

    test('saves, restores, and clears room drafts', () async {
      await ChatLocalStore.saveDraft('dm_1', 'Suvatthi hotu!');
      expect(await ChatLocalStore.loadDraft('dm_1'), 'Suvatthi hotu!');
      await ChatLocalStore.clearDraft('dm_1');
      expect(await ChatLocalStore.loadDraft('dm_1'), isEmpty);
    });

    test('evaluates overnight and daytime Quiet Hours windows', () {
      const overnight = QuietHoursConfig(
        enabled: true,
        startHour: 22,
        startMinute: 0,
        endHour: 5,
        endMinute: 0,
      );
      expect(overnight.isQuietAt(DateTime(2026, 1, 1, 23, 30)), isTrue);
      expect(overnight.isQuietAt(DateTime(2026, 1, 1, 4, 15)), isTrue);
      expect(overnight.isQuietAt(DateTime(2026, 1, 1, 12, 0)), isFalse);
      expect(overnight.formatWindow(), '22:00 – 05:00');
    });
  });

  group('Sticker recents & suggestions', () {
    test('records recent stickers deduplicated and suggests by keyword', () async {
      await PaliStickerService.recordRecentSticker('sadhu');
      await PaliStickerService.recordRecentSticker('metta');
      await PaliStickerService.recordRecentSticker('sadhu');
      final recent = await PaliStickerService.getRecentStickers();
      expect(recent.map((s) => s.id), ['sadhu', 'metta']);

      expect(
        PaliStickerService.suggestForText('သာဓု').map((s) => s.id),
        contains('sadhu'),
      );
      expect(
        PaliStickerService.suggestForText('good morning').map((s) => s.id),
        contains('suppabhatam'),
      );
    });
  });

  group('UI Polish Widgets', () {
    testWidgets('DhammaChatWallpaper, ShimmerSkeletonList, ReadingThemeBar', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: DhammaChatWallpaper(
              themeId: 'bodhi',
              child: Column(
                children: [
                  ReadingThemeBar(isMyanmar: true),
                  ShimmerSkeletonList(itemCount: 2),
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.byType(DhammaChatWallpaper), findsOneWidget);
      expect(find.byType(ReadingThemeBar), findsOneWidget);
      expect(find.byType(ShimmerSkeletonList), findsOneWidget);
    });

    testWidgets('ResponsiveTwoPane adapts between phone and tablet', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        const MaterialApp(
          home: ResponsiveTwoPane(
            master: Text('MASTER'),
            detail: Text('DETAIL'),
          ),
        ),
      );
      expect(find.text('MASTER'), findsOneWidget);
      expect(find.text('DETAIL'), findsNothing);

      tester.view.physicalSize = const Size(900, 800);
      await tester.pumpWidget(
        const MaterialApp(
          home: ResponsiveTwoPane(
            master: Text('MASTER'),
            detail: Text('DETAIL'),
          ),
        ),
      );
      expect(find.text('MASTER'), findsOneWidget);
      expect(find.text('DETAIL'), findsOneWidget);
    });

    testWidgets('StarredMessagesSheet renders empty state cleanly', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: StarredMessagesSheet(isMyanmar: true)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('သိမ်းထားသော စာ မရှိသေးပါ'), findsOneWidget);
    });
  });
}
