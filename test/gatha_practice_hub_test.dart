import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:palimala/app_data.dart';
import 'package:palimala/main.dart' show AppLanguage;
import 'package:palimala/screens/gatha_composer_screens.dart';
import 'package:palimala/screens/gatha_practice_hub_screen.dart';
import 'package:palimala/screens/sub_category_screen.dart';
import 'package:palimala/services/pali_chandas_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('MeterGapFillPuzzle bank integrity', () {
    test('every puzzle has a meter-valid answer and meter-invalid distractors', () {
      expect(kMeterGapFillPuzzles, isNotEmpty);
      for (final puzzle in kMeterGapFillPuzzles) {
        final correctLine = puzzle.buildRoman(puzzle.correctOptionRoman);
        final correctCheck = PaliChandasEngine.validateLine(
          correctLine,
          meter: puzzle.meter,
          padaNumber: puzzle.padaNumber,
        );
        expect(
          correctCheck.isValid,
          isTrue,
          reason:
              'Expected valid meter for "$correctLine" (${puzzle.meter.id}), got: ${correctCheck.issuesEn}',
        );

        for (final d in puzzle.distractors) {
          final wrongLine = puzzle.buildRoman(d.roman);
          final wrongCheck = PaliChandasEngine.validateLine(
            wrongLine,
            meter: puzzle.meter,
            padaNumber: puzzle.padaNumber,
          );
          expect(
            wrongCheck.isValid,
            isFalse,
            reason:
                'Distractor "$wrongLine" unexpectedly satisfied ${puzzle.meter.id}!',
          );
        }
      }
    });
  });

  group('GathaPracticeHubScreen widget tests', () {
    testWidgets('SubCategoryScreen shows Gāthā Hub card and opens Hub', (
      tester,
    ) async {
      final category = MainCategory(
        id: 'pali_gatha_composition',
        titleMm: 'ပါဠိဂါထာစီကုံးနည်း',
        titleEn: 'Pāḷi Verse Composition',
        icon: Icons.history_edu_rounded,
        subCategories: [
          SubCategory(
            titleMm: '၁။ လဟုနှင့် ဂရု',
            titleEn: '1. Lahu & Garu',
            level: 'beginner',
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
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('gatha_practice_hub_card')), findsOneWidget);
      await tester.tap(find.byKey(const Key('gatha_practice_hub_card')));
      await tester.pumpAndSettle();

      expect(find.text('ဂရု (+) / လဟု (-) အမြန်ခွဲဂိမ်း'), findsOneWidget);
      expect(find.text('ဂိုဏ်း ၈ ပါး ဖမ်းဂိမ်း'), findsOneWidget);
      expect(find.text('ဆန်းကိုက် ကွက်လပ်ဖြည့် ပဟေဠိ'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('ကိုယ်ပိုင် ဂါထာစီ စတူဒီယို'), 200);
      expect(find.text('ဂါထာစီ ပဟေဠိ'), findsOneWidget);
      expect(find.text('ကိုယ်ပိုင် ဂါထာစီ စတူဒီယို'), findsOneWidget);
    });

    testWidgets('LahuGaruSprintScreen responds to Lahu/Garu taps', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: LahuGaruSprintScreen(isMyanmar: true, random: Random(42)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('lahu_button')), findsOneWidget);
      expect(find.byKey(const Key('garu_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('lahu_button')));
      await tester.pumpAndSettle();

      expect(find.textContaining('/ 1'), findsOneWidget);
    });

    testWidgets('GanaMatcherGameScreen renders 8 Gaṇa choices and responds', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: GanaMatcherGameScreen(isMyanmar: true, random: Random(7)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('gana_choice_ma')), findsOneWidget);
      expect(find.byKey(const Key('gana_choice_na')), findsOneWidget);

      await tester.tap(find.byKey(const Key('gana_choice_ma')));
      await tester.pumpAndSettle();

      expect(find.text('နောက်တစ်ခု'), findsOneWidget);
    });

    testWidgets('MeterGapFillGameScreen validates tapped choice live', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MeterGapFillGameScreen(isMyanmar: false, random: Random(1)),
        ),
      );
      await tester.pumpAndSettle();

      final firstOption = find.byKey(const Key('gap_fill_option_0'));
      await tester.tap(firstOption);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Next Puzzle'), 200);
      expect(find.text('Next Puzzle'), findsOneWidget);
    });

    test('all GathaWordOrderPuzzles have meter-valid model answers', () {
      for (final p in kGathaWordOrderPuzzles) {
        final res = PaliChandasEngine.validateLine(
          p.fullRoman,
          meter: p.meter,
          padaNumber: p.padaNumber,
        );
        expect(
          res.isValid,
          isTrue,
          reason:
              'Word-order puzzle "${p.fullRoman}" failed ${p.meter.id}: ${res.issuesEn}',
        );
      }
    });

    testWidgets('GathaWordOrderBuilderScreen lets player place words and check', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: GathaWordOrderBuilderScreen(isMyanmar: false, random: Random(3)),
        ),
      );
      await tester.pumpAndSettle();

      // Tap all bank chips
      var idx = 0;
      while (find.byKey(Key('builder_bank_$idx')).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(Key('builder_bank_$idx')));
        await tester.pumpAndSettle();
        idx++;
      }
      expect(idx, greaterThanOrEqualTo(3));

      await tester.scrollUntilVisible(
        find.byKey(const Key('builder_check_button')),
        200,
      );
      await tester.tap(find.byKey(const Key('builder_check_button')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('builder_next_button')),
        200,
      );
      expect(find.byKey(const Key('builder_next_button')), findsOneWidget);
    });

    testWidgets('GathaComposerStudioScreen validates live Myanmar Pāḷi input', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: GathaComposerStudioScreen(isMyanmar: true),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('gatha_composer_input')),
        'မနောပုဗ္ဗင်္ဂမာ ဓမ္မာ၊\nမနောသေဋ္ဌာ မနောမယာ။',
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('သာဓု!'), findsOneWidget);
      expect(find.textContaining('ပါဒ (1)'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('ပါဒ (2)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('ပါဒ (2)'), findsOneWidget);
    });
  });
}
