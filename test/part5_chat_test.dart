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

      expect(await PaliChatService.getSavedBio(), isNull);
      await PaliChatService.setSavedBio('Pāḷi learner');
      expect(await PaliChatService.getSavedBio(), 'Pāḷi learner');
    });

    test('supports sentence starters, daily prompts and dual-script transliteration', () {
      expect(kPaliSentenceStarters.length, greaterThanOrEqualTo(10));
      expect(kDailyPaliPrompts.length, greaterThanOrEqualTo(7));

      final todayPrompt = getTodayPaliPrompt();
      expect(todayPrompt.paliRoman, isNotEmpty);
      expect(todayPrompt.paliMm, isNotEmpty);
      expect(todayPrompt.starterPali, isNotEmpty);

      // Transliteration accuracy (Roman <-> Myanmar)
      expect(PaliTransliteration.isRomanPali('buddha'), isTrue);
      expect(PaliTransliteration.isRomanPali('ဗုဒ္ဓ'), isFalse);
      expect(PaliTransliteration.romanToMyanmar('buddho'), 'ဗုဒ္ဓော');
      expect(PaliTransliteration.myanmarToRoman('ဗုဒ္ဓော'), 'buddho');
      expect(PaliTransliteration.myanmarToRoman('ဗုဒ္ဓေါ'), 'buddho');
      expect(PaliTransliteration.romanToMyanmar('dhammapāla'), 'ဓမ္မပါလ');
      expect(PaliTransliteration.myanmarToRoman('ဓမ္မပါလ'), 'dhammapāla');
      expect(PaliTransliteration.romanToMyanmar('paññā'), 'ပညာ');
      expect(PaliTransliteration.myanmarToRoman('ပညာ'), 'paññā');
      expect(PaliTransliteration.romanToMyanmar('tassa'), 'တဿ');
      expect(PaliTransliteration.myanmarToRoman('တဿ'), 'tassa');
      expect(PaliTransliteration.romanToMyanmar('saṅgho'), 'သင်္ဃော');
      expect(PaliTransliteration.myanmarToRoman('သင်္ဃော'), 'saṅgho');
      expect(PaliTransliteration.myanmarToRoman('အာစရိယ'), 'ācariya');
    });
  });

  group('PaliChatScreen Widget Tests', () {
    testWidgets('renders Telegram-style inbox and enters clean chat room', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: PaliChatScreen(isMyanmar: true),
        ),
      );
      await tester.pumpAndSettle();

      // Telegram Inbox shows title, pinned public room, DM & Private sections
      expect(find.text('ပါဠိစကားပြောခန်း'), findsOneWidget);
      expect(find.text('အများသုံး ပါဠိစကားပြောခန်း'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('တစ်ဦးချင်း စကားပြောခန်းများ'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('တစ်ဦးချင်း စကားပြောခန်းများ'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('ကိုယ်ပိုင်အခန်းများ'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('ကိုယ်ပိုင်အခန်းများ'), findsOneWidget);

      // Tap pinned public room to enter clean Room view
      await tester.scrollUntilVisible(
        find.text('အများသုံး ပါဠိစကားပြောခန်း'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('အများသုံး ပါဠိစကားပြောခန်း'));
      await tester.pumpAndSettle();

      // Clean Room AppBar without profile badge clutter or quick phrases
      expect(find.byIcon(Icons.badge_outlined), findsNothing);
      expect(find.text('အသင့်သုံး ဝါကျတို'), findsNothing);
      expect(find.text('ဝါကျ စတင်ပုံစံများ'), findsNothing);

      // Diacritic key inserts into composer & live script converter works
      await tester.tap(find.text('ā'));
      await tester.pump();

      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.controller?.text, 'ā');

      await tester.enterText(find.byType(TextField), 'buddho');
      await tester.tap(find.byIcon(Icons.translate_rounded));
      await tester.pump();
      expect(textField.controller?.text, 'ဗုဒ္ဓော');

      // Script toggle chip in Room AppBar switches between မြန်မာ and ရိုမာန်
      expect(find.text('မြန်မာ'), findsOneWidget);
      await tester.tap(find.text('မြန်မာ'));
      await tester.pumpAndSettle();
      expect(find.text('ရိုမာန်'), findsOneWidget);
    });

    testWidgets('opens dedicated ChatProfileScreen from inbox avatar and saves profile', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: PaliChatScreen(isMyanmar: true),
        ),
      );
      await tester.pumpAndSettle();

      // Tap profile avatar in Telegram Inbox AppBar
      await tester.tap(find.byKey(const Key('chat_inbox_profile_button')));
      await tester.pumpAndSettle();

      expect(find.text('စကားပြောခန်း ပရိုဖိုင်'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('ဖတ်ရှုမည့် ပါဠိစာလုံးပုံစံ'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('ဖတ်ရှုမည့် ပါဠိစာလုံးပုံစံ'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('ပါဠိလေ့လာမှု အဆင့်'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('ပါဠိလေ့လာမှု အဆင့်'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byType(TextField).first,
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(find.byType(TextField).first, 'Sīlānanda');
      await tester.scrollUntilVisible(
        find.text('ကိုယ်ရေး'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('ကိုယ်ရေး'));
      await tester.pumpAndSettle();
      expect(find.text('သီးသန့်စာ လက်ခံမည်'), findsOneWidget);
      await tester.tap(find.text('သိမ်းမည်'));
      await tester.pumpAndSettle();

      expect(await PaliChatService.getSavedDisplayName(), 'Sīlānanda');
    });

    testWidgets('Bottom Navigation includes Chat tab and opens Telegram inbox', (
      tester,
    ) async {
      await tester.pumpWidget(const PaliLearningApp());
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.forum_outlined), findsOneWidget);
      await tester.tap(find.byIcon(Icons.forum_outlined));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('ပါဠိစကားပြောခန်း'), findsWidgets);
      expect(find.text('အများသုံး ပါဠိစကားပြောခန်း'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);
    });
  });
}
