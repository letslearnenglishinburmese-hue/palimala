import 'package:flutter_test/flutter_test.dart';
import 'package:palimala/app_data.dart';
import 'package:palimala/data/pali_grammar_tables.dart';
import 'package:palimala/services/pali_game_level_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await AppDataRepository.loadBundled();
  });

  test('every generated game level has unambiguous unique MCQ choices', () {
    for (final tier in [0, 1, 2]) {
      final levels = PaliGameLevelEngine.buildLevelsForTier(tier);
      expect(levels, isNotEmpty);
      var sawPluralCase = false;
      var sawSingularCase = false;

      for (final lvl in levels) {
        for (var qi = 0; qi < lvl.mcqItems.length; qi++) {
          final q = lvl.mcqItems[qi];
          expect(q.optionsMm.length, 4, reason: '${lvl.id} Q$qi options count');
          expect(
            q.optionsMm.toSet().length,
            q.optionsMm.length,
            reason: '${lvl.id} Q$qi duplicate MM options: ${q.optionsMm}',
          );
          expect(
            q.optionsEn.toSet().length,
            q.optionsEn.length,
            reason: '${lvl.id} Q$qi duplicate EN options: ${q.optionsEn}',
          );
          expect(
            q.correctIndex,
            inInclusiveRange(0, q.optionsMm.length - 1),
            reason: '${lvl.id} Q$qi bad correctIndex',
          );

          // Noun case MCQs must have EXACTLY ONE grammatically valid option.
          if (lvl.mode == PaliGameMode.grammarMaster &&
              q.promptMm.contains('ဝိဘတ်')) {
            for (final p in kNounParadigms) {
              if (!q.promptMm.contains(p.chipLabelMm)) continue;
              final form = q.highlightMm ?? '';
              final validLabels = <String>{};
              for (final r in p.rows) {
                if (r.sgMm.split('/').map((s) => s.trim()).contains(form)) {
                  validLabels.add('${r.nameMm} ဧကဝုစ်');
                }
                if (r.plMm.split('/').map((s) => s.trim()).contains(form)) {
                  validLabels.add('${r.nameMm} ဗဟုဝုစ်');
                }
              }
              final matchingOpts = q.optionsMm
                  .where(validLabels.contains)
                  .toList();
              expect(
                matchingOpts.length,
                1,
                reason:
                    '${lvl.id} Q$qi ${p.chipLabelMm} "$form" matched $matchingOpts in ${q.optionsMm}',
              );
              expect(
                validLabels.contains(q.optionsMm[q.correctIndex]),
                isTrue,
              );
              if (q.optionsMm[q.correctIndex].contains('ဗဟုဝုစ်')) {
                sawPluralCase = true;
              } else {
                sawSingularCase = true;
              }
            }
          }
        }

        for (final p in lvl.orderItems) {
          expect(p.tokensMm, isNotEmpty);
          expect(p.tokensMm.length, p.tokensRoman.length);
        }
      }

      if (tier == 1 || tier == 2) {
        expect(sawSingularCase, isTrue);
        expect(sawPluralCase, isTrue);
      }
    }
  });
}
