import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:palimala/main.dart';
import 'package:palimala/pali_transliteration.dart';
import 'package:palimala/pali_validator.dart';
import 'package:palimala/screens/pali_game_arena_screen.dart';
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

      expect(await PaliChatService.getSavedPaliLevel(), 'vidu');
      await PaliChatService.setSavedPaliLevel('mahapandita');
      expect(await PaliChatService.getSavedPaliLevel(), 'mahapandita');
      expect(normalizePaliLevel('beginner'), 'vidu');
      expect(normalizePaliLevel('intermediate'), 'aggamahavidu');
      expect(normalizePaliLevel('advanced'), 'mahapandita');
      expect(canLevelPublishPaliPost('pandita'), isFalse);
      expect(canLevelPublishPaliPost('mahapandita'), isTrue);
      expect(canLevelPublishPaliPost('aggamahapandita'), isTrue);

      expect(await PaliChatService.getSavedAvatarColor(), isNull);
      await PaliChatService.setSavedAvatarColor(0xFF1565C0);
      expect(await PaliChatService.getSavedAvatarColor(), 0xFF1565C0);

      expect(await PaliChatService.getSavedBio(), isNull);
      await PaliChatService.setSavedBio('Pāḷi learner');
      expect(await PaliChatService.getSavedBio(), 'Pāḷi learner');

      // Annual auto-increment for Age & Vassa
      final currentYear = DateTime.now().year;
      expect(PaliChatService.computeEffectiveYears(25, currentYear), 25);
      expect(PaliChatService.computeEffectiveYears(25, currentYear - 2), 27);
      expect(PaliChatService.computeEffectiveYears(5, currentYear - 3), 8);

      // Sign-out clears local onboarding & account session completely
      await PaliChatService.setOnboardingCompleted(true);
      await PaliChatService.setSavedUserRole('bhikkhu');
      await PaliChatService.setSavedAge(30);
      await PaliChatService.setSavedVassa(6);
      await PaliChatService.signOutAccount();
      expect(await PaliChatService.isOnboardingCompleted(), isFalse);
      expect(await PaliChatService.getSavedDisplayName(), isNull);
      expect(await PaliChatService.getSavedAge(), isNull);
      expect(await PaliChatService.getSavedVassa(), isNull);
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
      expect(
        PaliTransliteration.romanToMyanmar('Kalyāṇamittehi'),
        'ကလျာဏမိတ္တေဟိ',
      );
      expect(PaliTransliteration.myanmarToRoman('အာစရိယ'), 'ācariya');
    });

    test('validates pure Myanmar and Roman Pāḷi while rejecting Burmese and English', () {
      // Valid Myanmar Pāḷi (including kinzi င်္ and virama stacking)
      expect(PaliLanguageValidator.validate('မင်္ဂလံ ဟောတု။').isValid, isTrue);
      expect(
        PaliLanguageValidator.validate('အဟံ အဇ္ဇ ပါဠိဘာသံ သိက္ခာမိ။').isValid,
        isTrue,
      );
      // Valid Roman Pāḷi containing enclitics me, no, hi
      expect(PaliLanguageValidator.validate('Evaṃ me sutaṃ.').isValid, isTrue);
      expect(
        PaliLanguageValidator.validate('Na hi verena verāni.').isValid,
        isTrue,
      );
      expect(
        PaliLanguageValidator.validate("No h'etaṃ bhante.").isValid,
        isTrue,
      );
      expect(
        PaliLanguageValidator.validate(
          'Āma, me khamanīyaṃ, sukhaṃ hoti.',
        ).isValid,
        isTrue,
      );
      expect(PaliLanguageValidator.validate('သာဓု သာဓု သာဓု။').isValid, isTrue);

      // Valid Roman Pāḷi (with or without diacritics)
      expect(
        PaliLanguageValidator.validate('Kacci te khamanīyaṃ?').isValid,
        isTrue,
      );
      expect(
        PaliLanguageValidator.validate('Aham viharaya gacchami.').isValid,
        isTrue,
      );

      // Reject everyday Burmese
      expect(PaliLanguageValidator.validate('နေကောင်းလားဗျ').isValid, isFalse);
      expect(PaliLanguageValidator.validate('ကျေးဇူးတင်ပါတယ်').isValid, isFalse);
      expect(PaliLanguageValidator.validate('ဟုတ်ကဲ့ပါ').isValid, isFalse);

      // Reject English
      expect(PaliLanguageValidator.validate('Hello how are you?').isValid, isFalse);
      expect(PaliLanguageValidator.validate('Good morning friend').isValid, isFalse);
      expect(PaliLanguageValidator.validate('quiz week zero').isValid, isFalse);
    });
  });

  group('PaliChatScreen Widget Tests', () {
    testWidgets('shows 2-language verified-email onboarding gate without Guest option', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        const MaterialApp(
          home: PaliChatScreen(isMyanmar: true),
        ),
      );
      await tester.pumpAndSettle();

      // Step 0: 2-language switcher (Myanmar / English only — no Pāḷi UI option)
      expect(find.text('ပါဠိစကားပြောခန်းမှ ကြိုဆိုပါသည်'), findsOneWidget);
      expect(find.text('မြန်မာ'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      expect(find.text('Pāḷi'), findsNothing);

      // No Guest button — verified Email+Password only
      expect(find.byKey(const Key('onboarding_guest_btn')), findsNothing);
      expect(find.byKey(const Key('onboarding_email_field')), findsOneWidget);
      expect(find.byKey(const Key('onboarding_password_field')), findsOneWidget);

      // Switch to English and verify English UI + Myanmar digits auto-convert to Western
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome to Pāḷi Chat'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('onboarding_email_field')),
        'test၁၂၃@gmail.com',
      );
      final emailField = tester.widget<TextField>(
        find.byKey(const Key('onboarding_email_field')),
      );
      expect(emailField.controller?.text, 'test123@gmail.com');
    });

    testWidgets('PaliGameArenaScreen displays 3 levels and launches interactive games', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        const MaterialApp(
          home: PaliGameArenaScreen(isMyanmar: true),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ပါဠိပဟေဠိကွင်း'), findsOneWidget);
      expect(find.text('အခြေခံ'), findsOneWidget);
      expect(find.text('အလယ်အလတ်'), findsOneWidget);
      expect(find.text('အဆင့်မြင့်'), findsOneWidget);

      // Switch to Intermediate tier and launch Level 1 (Fill the Blank)
      await tester.tap(find.text('အလယ်အလတ်'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('game_level_int_lvl_1')), findsOneWidget);
      expect(find.text('အဆင့် 1'), findsOneWidget);
      await tester.tap(find.byKey(const Key('game_level_int_lvl_1')));
      await tester.pumpAndSettle();

      expect(find.textContaining('အဆင့် 1'), findsOneWidget);
      expect(find.text('1 / 6'), findsOneWidget);
    });

    testWidgets('renders Telegram-style inbox and enters clean chat room', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'pali_chat_onboarding_completed': true,
      });
      await tester.pumpWidget(
        const MaterialApp(
          home: PaliChatScreen(isMyanmar: true),
        ),
      );
      await tester.pumpAndSettle();

      // Unified Telegram/WhatsApp Inbox shows pinned public room, direct & private chats & compact More menu
      expect(find.text('ပါဠိစကားပြောခန်း'), findsOneWidget);
      expect(find.byKey(const Key('chat_hub_more_menu_btn')), findsOneWidget);
      expect(find.text('အများသုံး ပါဠိစကားပြောခန်း'), findsOneWidget);
      expect(find.text('တစ်ဦးချင်းနှင့် ကိုယ်ပိုင်အခန်းများ'), findsOneWidget);

      // Tap pinned public room card to enter clean Room view
      await tester.tap(find.text('ပါဠိစကားပြောခန်း (Public)'));
      await tester.pumpAndSettle();

      // Clean Room AppBar without profile badge clutter or quick phrases
      expect(find.byIcon(Icons.badge_outlined), findsNothing);
      expect(find.text('အသင့်သုံး ဝါကျတို'), findsNothing);
      expect(find.text('ဝါကျ စတင်ပုံစံများ'), findsNothing);

      // Collapsible Roman Pāḷi diacritic bar starts collapsed, expands left, inserts & collapses
      expect(find.text('ī'), findsNothing);
      await tester.tap(find.byKey(const Key('pali_diacritic_toggle_btn')));
      await tester.pumpAndSettle();
      expect(find.text('ī'), findsOneWidget);
      await tester.tap(find.text('ā').first);
      await tester.pump();

      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.controller?.text, 'ā');

      await tester.tap(find.byKey(const Key('pali_diacritic_toggle_btn')));
      await tester.pumpAndSettle();
      expect(find.text('ī'), findsNothing);

      // Composer has AI grammar check icon instead of legacy script-convert icon
      expect(find.byIcon(Icons.translate_rounded), findsNothing);
      expect(find.byIcon(Icons.auto_awesome_rounded), findsOneWidget);

      // Script toggle chip in Room AppBar switches between မြန်မာ and ရိုမာန်
      expect(find.text('မြန်မာ'), findsOneWidget);
      await tester.tap(find.text('မြန်မာ'));
      await tester.pumpAndSettle();
      expect(find.text('ရိုမာန်'), findsOneWidget);
    });

    testWidgets('opens dedicated ChatProfileScreen from inbox avatar and saves profile', (tester) async {
      SharedPreferences.setMockInitialValues({
        'pali_chat_onboarding_completed': true,
      });
      await tester.pumpWidget(
        const MaterialApp(
          home: PaliChatScreen(isMyanmar: true),
        ),
      );
      await tester.pumpAndSettle();

      // Tap profile avatar in Telegram Inbox AppBar
      await tester.tap(find.byKey(const Key('chat_hub_more_menu_btn')));
      await tester.pumpAndSettle();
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
        find.text('📜 ပါဠိပညာရှင် ဘွဲ့လက်မှတ်'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('📜 ပါဠိပညာရှင် ဘွဲ့လက်မှတ်'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('chat_profile_name_field')),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(
        find.byKey(const Key('chat_profile_name_field')),
        'Sīlānanda',
      );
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

    testWidgets('Home 3-card row opens Chat and Posts tabs accurately', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'app_welcome_completed': true,
        'pali_chat_onboarding_completed': true,
      });
      await tester.pumpWidget(const PaliLearningApp());
      await tester.pumpAndSettle();

      // Bottom bar now has 4 destination tabs (no Chat icon in bottom bar).
      expect(find.byKey(const Key('home_game_arena_card')), findsOneWidget);
      expect(find.byKey(const Key('home_pali_posts_card')), findsOneWidget);
      expect(find.byKey(const Key('home_pali_chat_card')), findsOneWidget);
      expect(find.byKey(const Key('home_appbar_profile_button')), findsOneWidget);
      expect(find.text('ပါဠိပဟေဠိ'), findsOneWidget);
      expect(find.text('ပါဠိပို့စ်'), findsOneWidget);
      expect(find.text('ပါဠိပြော'), findsOneWidget);

      // Tapping ပါဠိပြော always opens Chatting inbox.
      await tester.tap(find.byKey(const Key('home_pali_chat_card')));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('ပါဠိစကားပြောခန်း'), findsWidgets);
      expect(find.text('အများသုံး ပါဠိစကားပြောခန်း'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);

      // Tapping ပါဠိပို့စ် always opens Pāḷi Posts tab (not Chatting).
      await tester.tap(find.byKey(const Key('home_pali_posts_card')));
      await tester.pumpAndSettle();
      expect(find.text('အများသုံး ပါဠိစကားပြောခန်း'), findsNothing);

      // Back to Home and tap ပါဠိပြော again — must switch back to Chatting.
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home_pali_chat_card')));
      await tester.pumpAndSettle();
      expect(find.text('အများသုံး ပါဠိစကားပြောခန်း'), findsOneWidget);
    });

    testWidgets('First launch shows 3-step AppWelcomeScreen before Home', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const PaliLearningApp());
      await tester.pumpAndSettle();

      // Page 1: Welcome + Language Selector
      expect(find.text('Pali Bank မှ ကြိုဆိုပါသည်'), findsOneWidget);
      expect(find.byKey(const Key('welcome_audio_taste_pill')), findsOneWidget);

      // Switch to English
      await tester.tap(find.byKey(const Key('welcome_lang_en')));
      await tester.pumpAndSettle();
      expect(find.text('Welcome to Pali Bank'), findsOneWidget);

      // Page 2 -> Page 3 -> Start Learning
      await tester.tap(find.byKey(const Key('welcome_next_btn')));
      await tester.pumpAndSettle();
      expect(
        find.text('Everything you need to master Pāḷi'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('welcome_next_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('welcome_start_btn')));
      await tester.pumpAndSettle();

      // Now on HomeScreen with NavigationBar & welcome completed persisted
      expect(find.byType(NavigationBar), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('app_welcome_completed'), isTrue);
    });
  });
}
