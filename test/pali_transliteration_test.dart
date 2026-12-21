import 'package:flutter_test/flutter_test.dart';
import 'package:palimala/pali_transliteration.dart';

void main() {
  test('removes noun gender labels from spoken transliteration', () {
    expect(paliRomanToKannada('Rūpa (M)'), paliRomanToKannada('Rūpa'));
    expect(paliRomanToKannada('Citta (N)'), paliRomanToKannada('Citta'));
    expect(paliRomanToKannada('Itthī (F)'), paliRomanToKannada('Itthī'));
    expect(
      paliRomanToKannada('Buddhaṃ (masculine)'),
      paliRomanToKannada('Buddhaṃ'),
    );
  });

  test('preserves ordinary words, phrases, and punctuation', () {
    expect(paliRomanToKannada('Buddhaṃ saraṇaṃ gacchāmi'), isNotEmpty);
    expect(paliRomanToKannada('dhamma, saṅgha!'), contains(','));
  });

  test('converts profile names and bios bidirectionally between Myanmar and Roman Pali', () {
    // Myanmar -> Roman (Profile name with capitalized words)
    expect(
      PaliTransliteration.convertScript(
        'အာနန္ဒော ထေရော',
        toMyanmar: false,
        capitalizeWords: true,
      ),
      'Ānando Thero',
    );
    expect(
      PaliTransliteration.convertScript(
        'ဓမ္မပါလ',
        toMyanmar: false,
        capitalizeWords: true,
      ),
      'Dhammapāla',
    );

    // Myanmar -> Roman (Bio sentence with capitalization)
    expect(
      PaliTransliteration.convertScript(
        'အဟံ ပါဠိဘာသံ သိက္ခာမိ။',
        toMyanmar: false,
        capitalizeSentences: true,
      ),
      'Ahaṃ pāḷibhāsaṃ sikkhāmi.',
    );

    // Roman -> Myanmar (Profile name & Bio)
    expect(
      PaliTransliteration.convertScript(
        'Dhammapāla',
        toMyanmar: true,
      ),
      'ဓမ္မပါလ',
    );
    expect(
      PaliTransliteration.convertScript(
        'Ahaṃ pāḷibhāsaṃ sikkhāmi.',
        toMyanmar: true,
      ),
      'အဟံ ပါဠိဘာသံ သိက္ခာမိ.',
    );

    // Mixed-script string converts remaining Myanmar parts when switching to Roman
    expect(
      PaliTransliteration.convertScript(
        'ဓမ္မ (Dhamma)',
        toMyanmar: false,
        capitalizeWords: true,
      ),
      'Dhamma (Dhamma)',
    );

    // Word-initial ည -> Ñ while medial ည -> ññ
    expect(
      PaliTransliteration.convertScript(
        'ညာဏ ပညာ',
        toMyanmar: false,
        capitalizeWords: true,
      ),
      'Ñāṇa Paññā',
    );
  });
}
