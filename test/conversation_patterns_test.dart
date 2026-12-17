import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:palimala/app_data.dart';
import 'package:palimala/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('bundles the Pali ability pattern and its five examples', () async {
    final categories = await AppDataRepository.loadBundled();
    final category = categories.singleWhere(
      (item) => item.id == 'conversation_patterns',
    );
    final lesson = category.subCategories.firstWhere(
      (item) => item.titleMm == '...တတ်တယ်၊ ...နိုင်တယ်',
    );

    expect(category.icon, Icons.school_rounded);
    expect(category.subCategories, hasLength(32));
    expect(
      category.subCategories.where((s) => s.level == 'intermediate'),
      hasLength(10),
    );
    expect(
      category.subCategories.where((s) => s.level == 'advanced'),
      hasLength(10),
    );
    expect(lesson.titleMm, '...တတ်တယ်၊ ...နိုင်တယ်');
    expect(lesson.descriptionMm, contains('ကတ္တား + ကြိယာအရင်း'));
    expect(lesson.descriptionEn, contains('Subject + verb stem'));
    expect(lesson.vocabList, hasLength(5));
    expect(
      lesson.vocabList!.map((item) => item.paliRoman),
      containsAll([
        'So potthakaṃ paṭhituṃ sakkoti.',
        'Tvaṃ pāḷibhāsaṃ bhāsituṃ sakkosi.',
        'So udake tarituṃ sakkoti.',
        'Āgantuko khippaṃ gantuṃ sakkoti.',
        'Paṇḍito dhammaṃ kathetuṃ sakkoti.',
      ]),
    );
  });

  testWidgets('shows ability examples and pronunciation controls', (
    tester,
  ) async {
    final lesson = SubCategory.fromJson({
      'titleMm': 'စွမ်းဆောင်နိုင်မှုကို ဖော်ပြခြင်း',
      'titleEn': 'Expressing Ability',
      'descriptionMm':
          'ပုံစံ — ကတ္တား + ကြိယာအရင်း + တုံ + သက္ကောတိ\n'
          'အဓိပ္ပာယ် — (လုပ်)နိုင်တယ်၊ (လုပ်)တတ်တယ်။',
      'descriptionEn':
          'Pattern — Subject + verb stem + tuṃ + sakkoti\n'
          'Meaning — can / be able to do something.',
      'vocabList': [
        {
          'paliMm': 'သော ပေါတ္ထကံ ပဌိတုံ သက္ကောတိ။',
          'paliRoman': 'So potthakaṃ paṭhituṃ sakkoti.',
          'translateMm': 'သူ စာအုပ်ဖတ်နိုင်တယ်။',
          'translateEn': 'He can read the book.',
        },
      ],
    });
    await tester.pumpWidget(
      MaterialApp(
        home: DetailContentScreen(
          subCategory: lesson,
          currentLang: AppLanguage.myanmar,
          onLanguageToggle: () {},
          savedWords: const {},
          onSavedWordToggle: (_) {},
        ),
      ),
    );

    expect(find.textContaining('ကတ္တား + ကြိယာအရင်း'), findsOneWidget);
    expect(find.text('၁။ သော ပေါတ္ထကံ ပဌိတုံ သက္ကောတိ။'), findsOneWidget);
    expect(find.text('သူ စာအုပ်ဖတ်နိုင်တယ်။'), findsOneWidget);
    expect(find.byTooltip('အသံနားထောင်ရန်'), findsWidgets);
  });

  testWidgets('splits conversation patterns into Beginner, Intermediate, and Advanced levels', (
    tester,
  ) async {
    final category = MainCategory(
      id: 'conversation_patterns',
      titleMm: 'ပါဠိစကားပြောပုံစံများ',
      titleEn: 'Pali Conversation Patterns',
      icon: Icons.school_rounded,
      subCategories: [
        SubCategory(
          titleMm: '...တတ်တယ်၊ ...နိုင်တယ်',
          titleEn: '...can / be able to do something',
          vocabList: const [],
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: SubCategoryScreen(
          category: category,
          currentLang: AppLanguage.myanmar,
          onLanguageToggle: () {},
          savedWords: const {},
          onSavedWordToggle: (_) {},
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('အခြေခံ'), findsOneWidget);
    expect(find.text('အလယ်အလတ်'), findsOneWidget);
    expect(find.text('အဆင့်မြင့်'), findsOneWidget);

    await tester.tap(find.text('အခြေခံ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('...တတ်တယ်၊ ...နိုင်တယ်'), findsOneWidget);
  });
}
