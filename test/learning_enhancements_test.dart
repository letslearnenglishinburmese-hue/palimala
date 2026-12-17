import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:palimala/app_data.dart';
import 'package:palimala/main.dart';
import 'package:palimala/widgets/tts_setup_guide_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('GrammarReferenceScreen displays noun cases and verb tenses', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: GrammarReferenceScreen(isMyanmar: true)),
    );

    expect(find.text('ပါဠိသဒ္ဒါ ဇယားများ'), findsOneWidget);
    expect(find.text('ပုရိသော'), findsOneWidget);

    await tester.tap(find.text('ကညာ (ထီ)'));
    await tester.pumpAndSettle();
    expect(find.text('ကညာ'), findsOneWidget);

    await tester.tap(find.text('မုနိ (ပု)'));
    await tester.pumpAndSettle();
    expect(find.text('မုနယော / မုနီ'), findsWidgets);

    await tester.tap(find.text('အာချာတ် ကြိယာ'));
    await tester.pumpAndSettle();
    expect(find.text('ပစတိ'), findsOneWidget);

    await tester.tap(find.text('ဓာတ်ဂိုဏ်း (၈)'));
    await tester.pumpAndSettle();
    expect(find.text('ဘဝတိ'), findsOneWidget);

    await tester.tap(find.text('၃။ ဒိဝါဒိဂိုဏ်း'));
    await tester.pumpAndSettle();
    expect(find.text('ဒိဗ္ဗတိ'), findsOneWidget);
  });

  testWidgets('SentenceBuilderScreen lets learner assemble and check sentence', (
    tester,
  ) async {
    final items = [
      const SentenceBuilderItem(
        paliMm: 'သော ပေါတ္ထကံ ပဌတိ။',
        paliRoman: 'So potthakaṃ paṭhati.',
        translateMm: 'သူ စာအုပ်ဖတ်နေတယ်။',
        translateEn: 'He reads a book.',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: SentenceBuilderScreen(
          items: items,
          isMyanmar: false,
          random: Random(42),
        ),
      ),
    );

    expect(find.text('He reads a book.'), findsOneWidget);

    // Use Hint three times to place each token in exact order
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Hint'));
      await tester.pump();
    }

    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();

    expect(find.text('Correct!'), findsOneWidget);
  });

  testWidgets('TtsSetupGuideDialog renders Android and iOS steps', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: TtsSetupGuideDialog(isMyanmar: true)),
      ),
    );

    expect(find.text('ပါဠိအသံထွက် တပ်ဆင်နည်း'), findsOneWidget);
    expect(find.text('Android'), findsOneWidget);
    expect(find.text('iOS (iPhone / iPad)'), findsOneWidget);
  });

  testWidgets('VocabularyQuizScreen offers missed-word review after wrong answer', (
    tester,
  ) async {
    final words = [
      VocabItem(
        paliMm: 'ပိတာ',
        paliRoman: 'Pitā',
        translateMm: 'အဖေ',
        translateEn: 'Father',
      ),
      VocabItem(
        paliMm: 'မာတာ',
        paliRoman: 'Mātā',
        translateMm: 'အမေ',
        translateEn: 'Mother',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: VocabularyQuizScreen(
          words: words,
          isMyanmar: false,
          random: Random(1),
        ),
      ),
    );

    // Question 1 is Pitā (Father): deliberately pick wrong answer "Mother"
    await tester.tap(find.text('Mother'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next question'));
    await tester.pumpAndSettle();

    // Question 2 is Mātā (Mother): pick correct answer "Mother"
    await tester.tap(find.text('Mother'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next question'));
    await tester.pumpAndSettle();

    expect(find.text('Review missed words (1)'), findsOneWidget);
  });
}
