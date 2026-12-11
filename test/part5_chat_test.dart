import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:palimala/main.dart';
import 'package:palimala/pali_transliteration.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_tts'),
          (call) async => 1,
        );
  });

  group('PaliChatService Tests', () {
    test('saves and retrieves display name and blocked UIDs', () async {
      expect(await PaliChatService.getSavedDisplayName(), isNull);
      await PaliChatService.setSavedDisplayName('Dhammapāla');
      expect(await PaliChatService.getSavedDisplayName(), 'Dhammapāla');

      await PaliChatService.blockUser('bad_uid_1');
      await PaliChatService.blockUser('bad_uid_2');
      var blocked = await PaliChatService.getBlockedUserIds();
      expect(blocked, containsAll(['bad_uid_1', 'bad_uid_2']));

      await PaliChatService.unblockUser('bad_uid_1');
      blocked = await PaliChatService.getBlockedUserIds();
      expect(blocked, isNot(contains('bad_uid_1')));
      expect(blocked, contains('bad_uid_2'));

      expect(await PaliChatService.getAllowDm(), isTrue);
      await PaliChatService.setAllowDm(false);
      expect(await PaliChatService.getAllowDm(), isFalse);

      expect(
        PaliChatService.buildDmRoomId('uid_b', 'uid_a'),
        'dm_uid_a_uid_b',
      );
      expect(PaliChatService.isValidPrivateCode('A3K9P2'), isTrue);
      expect(PaliChatService.isValidPrivateCode('a3k9p2'), isTrue);
      expect(PaliChatService.isValidPrivateCode('123'), isFalse);

      expect(await PaliChatService.getPreferredScript(), PaliChatScript.myanmar);
      await PaliChatService.setPreferredScript(PaliChatScript.roman);
      expect(await PaliChatService.getPreferredScript(), PaliChatScript.roman);

      expect(await PaliChatService.getSavedPaliLevel(), 'beginner');
      await PaliChatService.setSavedPaliLevel('intermediate');
      expect(await PaliChatService.getSavedPaliLevel(), 'intermediate');

      expect(await PaliChatService.getSavedAvatarColor(), isNull);
      await PaliChatService.setSavedAvatarColor(0xFF1565C0);
      expect(await PaliChatService.getSavedAvatarColor(), 0xFF1565C0);
    });

    test('supports sentence starters, daily prompts and dual-script transliteration', () {
      expect(kPaliSentenceStarters.length, greaterThanOrEqualTo(10));
      expect(kDailyPaliPrompts.length, greaterThanOrEqualTo(7));

      final todayPrompt = getTodayPaliPrompt();
      expect(todayPrompt.paliRoman, isNotEmpty);
      expect(todayPrompt.paliMm, isNotEmpty);
      expect(todayPrompt.starterPali, isNotEmpty);

      // Transliteration
      expect(PaliTransliteration.isRomanPali('buddha'), isTrue);
      expect(PaliTransliteration.isRomanPali('ဗုဒ္ဓ'), isFalse);
      expect(PaliTransliteration.romanToMyanmar('buddho'), contains('ဗု'));
      expect(PaliTransliteration.myanmarToRoman('ဗုဒ္ဓ'), startsWith('b'));
    });
  });

  group('PaliChatScreen Widget Tests', () {
    testWidgets('renders clean chat header, rooms button, and diacritic toolbar without quick phrases', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: PaliChatScreen(isMyanmar: true),
        ),
      );
      await tester.pumpAndSettle();

      // Clean profile header without sub-room clutter or quick phrases
      expect(find.text('ပါဠိစကားပြောခန်း'), findsOneWidget);
      expect(find.text('အခန်းများ'), findsOneWidget);
      expect(find.text('အသင့်သုံး ဝါကျတို'), findsNothing);
      expect(find.text('ဝါကျ စတင်ပုံစံများ'), findsNothing);
      expect(find.text('သဒ္ဒါနှင့် ဝါကျအမေးအဖြေ'), findsNothing);
      expect(find.text('ဓမ္မစာပေ ဆွေးနွေးခန်း'), findsNothing);

      // Diacritic key inserts into composer & live script converter works
      await tester.tap(find.text('ā'));
      await tester.pump();

      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.controller?.text, 'ā');

      await tester.enterText(find.byType(TextField), 'buddho');
      await tester.tap(find.byIcon(Icons.translate_rounded));
      await tester.pump();
      expect(
        PaliTransliteration.isRomanPali(textField.controller?.text ?? ''),
        isFalse,
      );

      // Script toggle chip in AppBar switches between မြန်မာ and Roman
      expect(find.text('မြန်မာ'), findsOneWidget);
      await tester.tap(find.text('မြန်မာ'));
      await tester.pumpAndSettle();
      expect(find.text('Roman'), findsOneWidget);
    });

    testWidgets('opens consolidated room switcher sheet for Public, Direct, and Private', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: PaliChatScreen(isMyanmar: true),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('နေ့စဉ် ပါဠိစကားဝိုင်း'), findsOneWidget);
      expect(find.byIcon(Icons.mic_rounded), findsNothing);

      // Scope choices are tucked neatly inside the Rooms sheet
      expect(find.text('အများသုံး'), findsNothing);
      await tester.tap(find.text('အခန်းများ'));
      await tester.pumpAndSettle();

      expect(find.text('အများသုံး'), findsOneWidget);
      expect(find.text('တစ်ဦးချင်း'), findsOneWidget);
      expect(find.text('ကိုယ်ပိုင်အခန်း'), findsOneWidget);

      await tester.tap(find.text('ကိုယ်ပိုင်အခန်း'));
      await tester.pumpAndSettle();
      expect(find.text('အခန်းသစ်'), findsOneWidget);
      expect(find.text('ကုဒ်ဖြင့်ဝင်'), findsOneWidget);

      await tester.tap(find.text('တစ်ဦးချင်း'));
      await tester.pumpAndSettle();
      expect(find.textContaining('သီးသန့်စကားပြောရန်'), findsWidgets);
    });

    testWidgets('sets display name and DM preference via badge dialog', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: PaliChatScreen(isMyanmar: true),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.badge_outlined));
      await tester.pumpAndSettle();

      expect(find.text('သင့်အမည် ထည့်သွင်းပါ'), findsOneWidget);
      expect(find.text('ဖတ်ရှုမည့် ပါဠိစာလုံးပုံစံ'), findsOneWidget);
      expect(find.text('ပါဠိလေ့လာမှု အဆင့်'), findsOneWidget);
      expect(find.text('Avatar အရောင်'), findsOneWidget);
      expect(find.text('သီးသန့်စာ (DM) လက်ခံမည်'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'Sīlānanda');
      await tester.tap(find.text('သိမ်းဆည်းမည်'));
      await tester.pumpAndSettle();

      expect(await PaliChatService.getSavedDisplayName(), 'Sīlānanda');
    });

    testWidgets('Bottom Navigation includes Chat tab and opens embedded chat', (
      tester,
    ) async {
      await tester.pumpWidget(const PaliLearningApp());
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.forum_outlined), findsOneWidget);
      await tester.tap(find.byIcon(Icons.forum_outlined));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('ပါဠိစကားပြောခန်း'), findsWidgets);
      expect(find.text('အခန်းများ'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);
    });
  });
}
