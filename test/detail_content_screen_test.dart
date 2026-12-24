import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:palimala/app_data.dart';
import 'package:palimala/main.dart' show AppLanguage;
import 'package:palimala/screens/detail_content_screen.dart';

void main() {
  testWidgets(
    'DetailContentScreen renders long guidelines with inner em-dashes without overflow and keeps examples visible',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final subCategory = SubCategory(
        titleMm: '၂။ ကြိယာဝိသေသနပုဒ်ရေးနည်း',
        titleEn: '2. Adverbs (Kriyāvisesana)',
        level: 'advanced',
        descriptionMm:
            'ပုံစံ — ကတ္တား + (ကံ/အခြားပုဒ်) + ကြိယာဝိသေသန (-ံ / နိပါတ်) + ကြိယာ\n'
            'ညွှန်ကြားချက် —\n'
            '၁။ ကြိယာ၏ ပြုမူပုံ၊ အမြန်အနှေး၊ အခြေအနေ စသည်ကို အထူးပြုဖော်ပြသောပုဒ်ကို ကြိယာဝိသေသနပုဒ်ဟု ခေါ်သည်။\n'
            '၂။ ဝိသေသနပုဒ်များကို ကြိယာဝိသေသနအဖြစ် သုံးသောအခါ ကတ္တား၏ လိင်၊ ဝုစ် မည်သို့ပင်ရှိစေကာမူ နပုံးလိင် ဒုတိယာဝိဘတ် ဧကဝုစ် (-ံ) ပုံစံဖြင့်သာ (ဥပမာ — သုခံ၊ သီဃံ၊ သဏိကံ၊ မဓုရံ၊ သာဓုကံ) အမြဲရေးရမည်။\n'
            '၃။ သမ္မာ၊ တုဏှီ စသော နိပါတ်ပုဒ်များသည် လိင်၊ ဝုစ်၊ ဝိဘတ် မပြောင်းလဲဘဲ ကြိယာဝိသေသနအဖြစ် တိုက်ရိုက်သုံးနိုင်သည်။',
        descriptionEn:
            'Pattern — Subject + Adverb + Verb\n'
            'Guidelines —\n'
            '1. An adverb modifies a verb.\n'
            '2. Use neuter accusative singular (-ṃ) such as (e.g. — sukhaṃ, sīghaṃ).',
        vocabList: [
          VocabItem(
            paliMm: 'သီလဝါ ပုရိသော သုခံ သယတိ။',
            paliRoman: 'Sīlavā puriso sukhaṃ sayati.',
            translateMm: 'သီလရှိတဲ့သူက အေးအေးချမ်းချမ်း အိပ်ရတယ်။',
            translateEn: 'A virtuous person sleeps peacefully.',
          ),
          VocabItem(
            paliMm: 'အဿော မဂ္ဂေန သီဃံ ဓာဝတိ။',
            paliRoman: 'Asso maggena sīghaṃ dhāvati.',
            translateMm: 'မြင်းက လမ်းပေါ်မှာ မြန်မြန်ပြေးနေတယ်။',
            translateEn: 'The horse runs quickly along the road.',
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: DetailContentScreen(
            subCategory: subCategory,
            currentLang: AppLanguage.myanmar,
            onLanguageToggle: () {},
            savedWords: const {},
            onSavedWordToggle: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Collapsed by default: pattern and expand button are immediately visible,
      // and there is zero layout overflow even on a narrow 360px screen.
      expect(find.text('ပုံစံ'), findsOneWidget);
      expect(find.text('ညွှန်ကြားချက် အပြည့်အစုံဖတ်ရန်'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Expand guidelines: no horizontal overflow even with inner em-dash.
      await tester.ensureVisible(find.text('ညွှန်ကြားချက် အပြည့်အစုံဖတ်ရန်'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ညွှန်ကြားချက် အပြည့်အစုံဖတ်ရန်'));
      await tester.pumpAndSettle();

      expect(find.text('ညွှန်ကြားချက် ချုံ့ထားရန်'), findsOneWidget);
      expect(find.text('ညွှန်ကြားချက်'), findsOneWidget);
      expect(
        find.textContaining('(ဥပမာ — သုခံ၊ သီဃံ၊ သဏိကံ၊ မဓုရံ၊ သာဓုကံ)'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      // Scrolling down smoothly reveals the example sentences.
      await tester.scrollUntilVisible(
        find.text('၁။ သီလဝါ ပုရိသော သုခံ သယတိ။'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('၁။ သီလဝါ ပုရိသော သုခံ သယတိ။'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
