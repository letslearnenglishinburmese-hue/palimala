import 'package:flutter_test/flutter_test.dart';
import 'package:palimala/pali_name_helper.dart';

void main() {
  group('PaliNameHelper', () {
    test('all male and female suggestions are valid pure Pāḷi names', () {
      expect(PaliNameHelper.maleNames.length, 80);
      expect(PaliNameHelper.femaleNames.length, 80);
      expect(
        PaliNameHelper.maleNames.map((n) => n.roman.toLowerCase()).toSet().length,
        PaliNameHelper.maleNames.length,
        reason: 'maleNames must not contain duplicate Roman names',
      );
      expect(
        PaliNameHelper.femaleNames.map((n) => n.roman.toLowerCase()).toSet().length,
        PaliNameHelper.femaleNames.length,
        reason: 'femaleNames must not contain duplicate Roman names',
      );
      for (final s in PaliNameHelper.allSuggestions) {
        expect(
          PaliNameHelper.validatePaliName(s.myanmar).isValid,
          isTrue,
          reason: 'Myanmar name should be valid: ${s.myanmar}',
        );
        expect(
          PaliNameHelper.validatePaliName(s.roman).isValid,
          isTrue,
          reason: 'Roman name should be valid: ${s.roman}',
        );
        expect(PaliNameHelper.isPurePaliName(s.myanmar), isTrue);
        expect(PaliNameHelper.isPurePaliName(s.roman), isTrue);
      }
    });

    test('strips Myanmar and English honorifics and suggests clean name', () {
      final r1 = PaliNameHelper.validatePaliName('အရှင်ဣန္ဒက');
      expect(r1.isValid, isFalse);
      expect(r1.removedPrefix, 'အရှင်');
      expect(r1.suggestedClean, 'ဣန္ဒက');

      final r2 = PaliNameHelper.validatePaliName('Ven. Indaka');
      expect(r2.isValid, isFalse);
      expect(r2.suggestedClean, 'Indaka');

      final r3 = PaliNameHelper.validatePaliName('ရှင်သောဘိတ');
      expect(r3.isValid, isFalse);
      expect(r3.suggestedClean, 'သောဘိတ');

      final r4 = PaliNameHelper.validatePaliName('Nun Dhammā');
      expect(r4.isValid, isFalse);
      expect(r4.suggestedClean, 'Dhammā');

      final r5 = PaliNameHelper.validatePaliName('ဦးဓမ္မပါလ');
      expect(r5.isValid, isFalse);
      expect(r5.suggestedClean, 'ဓမ္မပါလ');

      // Ensure valid Pāḷi names starting with မ are NOT mistaken for prefix `မ `
      expect(PaliNameHelper.validatePaliName('မေတ္တာ').isValid, isTrue);
      expect(PaliNameHelper.validatePaliName('မဟိန္ဒ').isValid, isTrue);
    });

    test('rejects non-Pāḷi, Burmese marks, digits, and @ in display names', () {
      expect(PaliNameHelper.validatePaliName('Full Moon@Punnamī').isValid, isFalse);
      expect(PaliNameHelper.validatePaliName('yee mon').isValid, isFalse);
      expect(PaliNameHelper.validatePaliName('မောင်မောင်').isValid, isFalse);
      expect(PaliNameHelper.validatePaliName('Indaka123').isValid, isFalse);
      expect(PaliNameHelper.validatePaliName('ဣန္ဒက၁၂').isValid, isFalse);
      expect(PaliNameHelper.validatePaliName('Dhamma-pāla').isValid, isFalse);
      expect(PaliNameHelper.validatePaliName('Indaka.').isValid, isFalse);
      expect(PaliNameHelper.validatePaliName('Indaka\u200B').isValid, isFalse);
      expect(PaliNameHelper.validatePaliName('Hello').isValid, isFalse);
    });

    test('cleanNameForInitial strips honorifics and leading symbols', () {
      expect(PaliNameHelper.cleanNameForInitial('Ven. Indaka'), 'Indaka');
      expect(PaliNameHelper.cleanNameForInitial('အရှင် ဣန္ဒက'), 'ဣန္ဒက');
      expect(PaliNameHelper.cleanNameForInitial('Sāmaṇera Sobhita'), 'Sobhita');
      expect(PaliNameHelper.cleanNameForInitial('  123 Mettā'), 'Mettā');
      expect(PaliNameHelper.cleanNameForInitial(''), '');
    });

    test('auto-converts pure Pāḷi names and leaves legacy names untouched', () {
      expect(
        PaliNameHelper.formatForScript('ဣန္ဒက', toMyanmar: false),
        'Indaka',
      );
      expect(
        PaliNameHelper.formatForScript('Indaka', toMyanmar: true),
        'ဣန္ဒက',
      );
      expect(
        PaliNameHelper.formatForScript('Full Moon@Punnamī', toMyanmar: true),
        'Full Moon@Punnamī',
      );
      expect(
        PaliNameHelper.formatForScript('yee mon', toMyanmar: true),
        'yee mon',
      );
    });

    test('adds automatic role honorific without duplicating prefixes', () {
      expect(
        PaliNameHelper.formatDisplayNameWithRole(
          rawName: 'ဣန္ဒက',
          userRole: 'bhikkhu',
          isMyanmar: true,
        ),
        'အရှင် ဣန္ဒက',
      );
      expect(
        PaliNameHelper.formatDisplayNameWithRole(
          rawName: 'ဣန္ဒက',
          userRole: 'bhikkhu',
          isMyanmar: false,
        ),
        'Ven. Indaka',
      );
      expect(
        PaliNameHelper.formatDisplayNameWithRole(
          rawName: 'အရှင်ဣန္ဒက',
          userRole: 'bhikkhu',
          isMyanmar: true,
        ),
        'အရှင် ဣန္ဒက',
      );
      expect(
        PaliNameHelper.formatDisplayNameWithRole(
          rawName: 'သောဘိတ',
          userRole: 'samanera',
          isMyanmar: false,
        ),
        'Sāmaṇera Sobhita',
      );
      expect(
        PaliNameHelper.formatDisplayNameWithRole(
          rawName: 'ဓမ္မာ',
          userRole: 'silashin',
          isMyanmar: true,
        ),
        'ဆရာလေး ဓမ္မာ',
      );
      expect(
        PaliNameHelper.formatDisplayNameWithRole(
          rawName: 'ဓမ္မာ',
          userRole: 'silashin',
          isMyanmar: false,
        ),
        'Ven. Dhammā',
      );
      expect(
        PaliNameHelper.formatDisplayNameWithRole(
          rawName: 'မေတ္တာ',
          userRole: 'lay_female',
          isMyanmar: false,
        ),
        'Mettā',
      );
    });
  });
}
