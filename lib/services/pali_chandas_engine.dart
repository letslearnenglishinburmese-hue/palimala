/// Pure Dart Pāḷi prosody (Chandas / ဆန်း) engine based on Vuttodaya rules.
///
/// Uses `+` for Garu (heavy, 2 morae) and `-` for Lahu (light, 1 mora).
/// Supports both Pāḷi Roman (IAST) and Myanmar-script Pāḷi input:
/// - Syllable segmentation
/// - Garu (`+`) vs. Lahu (`-`) classification
/// - Eight classical Gaṇas (မ ယ ရ သ တ ဇ ဘ န)
/// - Meter validation for Pathyāvatta, Indavajirā, Upendavajirā, Upajāti,
///   Dodhaka, Vaṃsaṭṭha, Indavaṃsa, Toṭaka, Rucirā, Vasantatilakā, Mālinī,
///   Saddūlavikkīḷita, Saddharā, Ariyā, Gīti, and Vetālīya.
library;

enum SyllableWeight { lahu, garu }

enum WeightReason {
  shortVowel,
  longVowel,
  niggahita,
  beforeConjunct,
}

class ChandasSyllable {
  final String text;
  final SyllableWeight weight;
  final WeightReason reason;

  const ChandasSyllable({
    required this.text,
    required this.weight,
    required this.reason,
  });

  bool get isGaru => weight == SyllableWeight.garu;
  bool get isLahu => weight == SyllableWeight.lahu;
  int get morae => isGaru ? 2 : 1;

  /// Canonical symbol (`+` for Garu, `-` for Lahu).
  String get asciiSymbol => isGaru ? '+' : '-';

  /// Display symbol (`+` for Garu, `-` for Lahu).
  String get displaySymbol => isGaru ? '+' : '-';

  String explanationMm() => switch (reason) {
    WeightReason.shortVowel =>
      'ရဿသရဖြစ်ပြီး နောက်မှ သံယုဂ်/နိဂ္ဂဟိတ် မရှိ၍ လဟု (-) ဖြစ်သည်။',
    WeightReason.longVowel =>
      'ဒီဃသရ (ā, ī, ū, e, o) ပါဝင်၍ ဒီဃဂရု (+) ဖြစ်သည်။',
    WeightReason.niggahita =>
      'နိဂ္ဂဟိတ် (ံ / ṃ) နှောင်းသောကြောင့် ဂရု (+) ဖြစ်သည်။',
    WeightReason.beforeConjunct =>
      'နောက်မှ သံယုဂ် (ဗျည်းနှစ်လုံးဆင့်) နှောင်းသောကြောင့် ဂရု (+) ဖြစ်သည်။',
  };

  String explanationEn() => switch (reason) {
    WeightReason.shortVowel =>
      'Short vowel with no following conjunct or niggahīta → Lahu (-).',
    WeightReason.longVowel =>
      'Contains a long vowel (ā, ī, ū, e, o) → Garu (+).',
    WeightReason.niggahita => 'Followed by niggahīta (ṃ) → Garu (+).',
    WeightReason.beforeConjunct =>
      'Short vowel followed by a conjunct consonant → Garu (+).',
  };
}

enum ChandasGana {
  ma(
    pattern: '+++',
    nameMm: 'မဂိုဏ်း',
    nameEn: 'Ma',
    shortMm: 'မ',
    ruleMm: 'ဂရုသုံးလုံး (+ + +)',
  ),
  na(
    pattern: '---',
    nameMm: 'နဂိုဏ်း',
    nameEn: 'Na',
    shortMm: 'န',
    ruleMm: 'လဟုသုံးလုံး (- - -)',
  ),
  bha(
    pattern: '+--',
    nameMm: 'ဘဂိုဏ်း',
    nameEn: 'Bha',
    shortMm: 'ဘ',
    ruleMm: 'အစဂရု (+ - -)',
  ),
  ya(
    pattern: '-++',
    nameMm: 'ယဂိုဏ်း',
    nameEn: 'Ya',
    shortMm: 'ယ',
    ruleMm: 'အစလဟု (- + +)',
  ),
  ja(
    pattern: '-+-',
    nameMm: 'ဇဂိုဏ်း',
    nameEn: 'Ja',
    shortMm: 'ဇ',
    ruleMm: 'အလယ်ဂရု (- + -)',
  ),
  sa(
    pattern: '--+',
    nameMm: 'သဂိုဏ်း',
    nameEn: 'Sa',
    shortMm: 'သ',
    ruleMm: 'အဆုံးဂရု (- - +)',
  ),
  ra(
    pattern: '+-+',
    nameMm: 'ရဂိုဏ်း',
    nameEn: 'Ra',
    shortMm: 'ရ',
    ruleMm: 'အလယ်လဟု (+ - +)',
  ),
  ta(
    pattern: '++-',
    nameMm: 'တဂိုဏ်း',
    nameEn: 'Ta',
    shortMm: 'တ',
    ruleMm: 'အဆုံးလဟု (+ + -)',
  );

  final String pattern;
  final String nameMm;
  final String nameEn;
  final String shortMm;
  final String ruleMm;

  const ChandasGana({
    required this.pattern,
    required this.nameMm,
    required this.nameEn,
    required this.shortMm,
    required this.ruleMm,
  });

  String get displayPattern => pattern.split('').join(' ');

  static ChandasGana? fromPattern(String asciiPattern) {
    final normalized = asciiPattern.replaceAll(' ', '');
    for (final g in ChandasGana.values) {
      if (g.pattern == normalized) return g;
    }
    return null;
  }
}

enum ChandasMeter {
  pathyavatta(
    id: 'pathyavatta',
    nameMm: 'ပထျာဝတ္တ (၈ လုံးဖွဲ့)',
    nameEn: 'Pathyāvatta (8 syllables)',
    expectedSyllables: 8,
    fixedPattern: null,
  ),
  indavajira(
    id: 'indavajira',
    nameMm: 'ဣန္ဒဝဇိရာ (၁၁ လုံးဖွဲ့)',
    nameEn: 'Indavajirā (11 syllables)',
    expectedSyllables: 11,
    fixedPattern: '++-++--+-++',
  ),
  upendavajira(
    id: 'upendavajira',
    nameMm: 'ဥပေန္ဒဝဇိရာ (၁၁ လုံးဖွဲ့)',
    nameEn: 'Upendavajirā (11 syllables)',
    expectedSyllables: 11,
    fixedPattern: '-+-++--+-++',
  ),
  upajati(
    id: 'upajati',
    nameMm: 'ဥပဇာတိ (၁၁ လုံးဖွဲ့)',
    nameEn: 'Upajāti (11 syllables)',
    expectedSyllables: 11,
    fixedPattern: null,
  ),
  dodhaka(
    id: 'dodhaka',
    nameMm: 'ဒေါဓက (၁၁ လုံးဖွဲ့)',
    nameEn: 'Dodhaka (11 syllables)',
    expectedSyllables: 11,
    fixedPattern: '+--+--+--++',
  ),
  vamsattha(
    id: 'vamsattha',
    nameMm: 'ဝံသဋ္ဌ (၁၂ လုံးဖွဲ့)',
    nameEn: 'Vaṃsaṭṭha (12 syllables)',
    expectedSyllables: 12,
    fixedPattern: '-+-++--+-+-+',
  ),
  indavamsa(
    id: 'indavamsa',
    nameMm: 'ဣန္ဒဝံသ (၁၂ လုံးဖွဲ့)',
    nameEn: 'Indavaṃsa (12 syllables)',
    expectedSyllables: 12,
    fixedPattern: '++-++--+-+-+',
  ),
  totaka(
    id: 'totaka',
    nameMm: 'တောဋက (၁၂ လုံးဖွဲ့)',
    nameEn: 'Toṭaka (12 syllables)',
    expectedSyllables: 12,
    fixedPattern: '--+--+--+--+',
  ),
  rucira(
    id: 'rucira',
    nameMm: 'ရုစိရာ (၁၃ လုံးဖွဲ့)',
    nameEn: 'Rucirā (13 syllables)',
    expectedSyllables: 13,
    fixedPattern: '-+-+----+-+-+',
  ),
  vasantatilaka(
    id: 'vasantatilaka',
    nameMm: 'ဝသန္တတိလကာ (၁၄ လုံးဖွဲ့)',
    nameEn: 'Vasantatilakā (14 syllables)',
    expectedSyllables: 14,
    fixedPattern: '++-+---+--+-++',
  ),
  malini(
    id: 'malini',
    nameMm: 'မာလိနီ (၁၅ လုံးဖွဲ့)',
    nameEn: 'Mālinī (15 syllables)',
    expectedSyllables: 15,
    fixedPattern: '------+++-++-++',
  ),
  saddulavikkilita(
    id: 'saddulavikkilita',
    nameMm: 'သဒ္ဒူလဝိက္ကီဠိတ (၁၉ လုံးဖွဲ့)',
    nameEn: 'Saddūlavikkīḷita (19 syllables)',
    expectedSyllables: 19,
    fixedPattern: '+++--+-+---++-++-++',
  ),
  saddhara(
    id: 'saddhara',
    nameMm: 'သဒ္ဓရာ (၂၁ လုံးဖွဲ့)',
    nameEn: 'Saddharā (21 syllables)',
    expectedSyllables: 21,
    fixedPattern: '++++-++------++-++-++',
  ),
  ariya(
    id: 'ariya',
    nameMm: 'အရိယာ (၁၂-၁၈-၁၂-၁၅ မတြာ)',
    nameEn: 'Ariyā (12-18-12-15 morae)',
    expectedSyllables: null,
    fixedPattern: null,
  ),
  giti(
    id: 'giti',
    nameMm: 'ဂီတိ (၁၂-၁၈-၁၂-၁၈ မတြာ)',
    nameEn: 'Gīti (12-18-12-18 morae)',
    expectedSyllables: null,
    fixedPattern: null,
  ),
  vetaliya(
    id: 'vetaliya',
    nameMm: 'ဝေတာလီ (၆/၈ မတြာ + ရ,လ,ဂ)',
    nameEn: 'Vetālīya (6/8 morae + Ra-La-Ga)',
    expectedSyllables: null,
    fixedPattern: null,
  );

  final String id;
  final String nameMm;
  final String nameEn;
  final int? expectedSyllables;
  final String? fixedPattern;

  const ChandasMeter({
    required this.id,
    required this.nameMm,
    required this.nameEn,
    required this.expectedSyllables,
    required this.fixedPattern,
  });

  bool get isMoraMeter =>
      this == ChandasMeter.ariya ||
      this == ChandasMeter.giti ||
      this == ChandasMeter.vetaliya;
}

class MeterLineValidation {
  final ChandasMeter meter;
  final int padaNumber; // 1..4
  final String normalizedRoman;
  final List<ChandasSyllable> syllables;
  final List<ChandasGana> ganas;
  final Set<int> mismatchedIndices;
  final bool isValid;
  final List<String> issuesMm;
  final List<String> issuesEn;

  const MeterLineValidation({
    required this.meter,
    required this.padaNumber,
    required this.normalizedRoman,
    required this.syllables,
    required this.ganas,
    required this.mismatchedIndices,
    required this.isValid,
    required this.issuesMm,
    required this.issuesEn,
  });

  int get syllableCount => syllables.length;
  int get totalMorae => syllables.fold(0, (sum, s) => sum + s.morae);
  String get asciiPattern => syllables.map((s) => s.asciiSymbol).join();
  String get displayPattern => syllables.map((s) => s.displaySymbol).join(' ');
}

final class PaliChandasEngine {
  PaliChandasEngine._();

  static const Set<String> _longVowels = {'ā', 'ī', 'ū', 'e', 'o'};
  static const Set<String> _allVowels = {'a', 'i', 'u', 'ā', 'ī', 'ū', 'e', 'o'};

  static const List<String> _aspiratedConsonants = [
    'kh',
    'gh',
    'ch',
    'jh',
    'ṭh',
    'ḍh',
    'th',
    'dh',
    'ph',
    'bh',
  ];

  static const Set<String> _singleConsonants = {
    'k',
    'g',
    'ṅ',
    'c',
    'j',
    'ñ',
    'ṭ',
    'ḍ',
    'ṇ',
    't',
    'd',
    'n',
    'p',
    'b',
    'm',
    'y',
    'r',
    'l',
    'ḷ',
    'v',
    'w',
    's',
    'h',
  };

  static const Map<String, String> _mmIndependentVowels = {
    'အ': 'a',
    'ဣ': 'i',
    'ဤ': 'ī',
    'ဥ': 'u',
    'ဦ': 'ū',
    'ဧ': 'e',
    'ဩ': 'o',
  };

  static const Map<String, String> _mmConsonants = {
    'က': 'k',
    'ခ': 'kh',
    'ဂ': 'g',
    'ဃ': 'gh',
    'င': 'ṅ',
    'စ': 'c',
    'ဆ': 'ch',
    'ဇ': 'j',
    'ဈ': 'jh',
    'ဉ': 'ñ',
    'ည': 'ñ',
    'ဋ': 'ṭ',
    'ဌ': 'ṭh',
    'ဍ': 'ḍ',
    'ဎ': 'ḍh',
    'ဏ': 'ṇ',
    'တ': 't',
    'ထ': 'th',
    'ဒ': 'd',
    'ဓ': 'dh',
    'န': 'n',
    'ပ': 'p',
    'ဖ': 'ph',
    'ဗ': 'b',
    'ဘ': 'bh',
    'မ': 'm',
    'ယ': 'y',
    'ရ': 'r',
    'လ': 'l',
    'ဝ': 'v',
    'သ': 's',
    'ဟ': 'h',
    'ဠ': 'ḷ',
  };

  static bool containsMyanmarScript(String input) =>
      RegExp(r'[\u1000-\u109F]').hasMatch(input);

  /// Converts Myanmar-script Pāḷi to normalized Roman (IAST) Pāḷi.
  static String myanmarPaliToRoman(String input) {
    if (!containsMyanmarScript(input)) {
      return _normalizeRoman(input);
    }

    final chars = input.runes.map(String.fromCharCode).toList(growable: false);
    final out = StringBuffer();
    var i = 0;

    while (i < chars.length) {
      final ch = chars[i];

      // Kinzi: င + ် (\u103A) + ္ (\u1039) sits before the following consonant.
      if (ch == 'င' &&
          i + 2 < chars.length &&
          chars[i + 1] == '\u103A' &&
          chars[i + 2] == '\u1039') {
        out.write('ṅ');
        i += 3;
        continue;
      }

      // Great sa ligature: ဿ -> ssa (inherent 'a' unless followed by vowel/virama)
      if (ch == 'ဿ') {
        i++;
        if (i < chars.length &&
            (chars[i] == '\u1039' || chars[i] == '\u103A')) {
          out.write('ss');
          i++;
          continue;
        }
        final (vowel, hasNiggahita, nextIdx) = _readMyanmarVowelCluster(
          chars,
          i,
        );
        i = nextIdx;
        out.write('ss');
        out.write(vowel ?? 'a');
        if (hasNiggahita) out.write('ṃ');
        continue;
      }

      // Independent vowel
      if (_mmIndependentVowels.containsKey(ch)) {
        final baseVowel = _mmIndependentVowels[ch]!;
        i++;
        if (ch == 'အ') {
          final (vowel, hasNiggahita, nextIdx) = _readMyanmarVowelCluster(
            chars,
            i,
          );
          i = nextIdx;
          out.write(vowel ?? 'a');
          if (hasNiggahita) out.write('ṃ');
        } else {
          out.write(baseVowel);
          if (i < chars.length && chars[i] == '\u1036') {
            out.write('ṃ');
            i++;
          }
        }
        continue;
      }

      // Great ña ligature: ည -> ññ after a vowel (e.g. ပုည puñña, ပညာ paññā)
      if (ch == 'ည') {
        i++;
        final prevStr = out.toString();
        final afterVowel =
            prevStr.isNotEmpty &&
            _allVowels.contains(prevStr.substring(prevStr.length - 1));
        out.write(afterVowel ? 'ññ' : 'ñ');
        if (i < chars.length &&
            (chars[i] == '\u1039' || chars[i] == '\u103A')) {
          i++;
          continue;
        }
        final (vowel, hasNiggahita, nextIdx) = _readMyanmarVowelCluster(
          chars,
          i,
        );
        i = nextIdx;
        out.write(vowel ?? 'a');
        if (hasNiggahita) out.write('ṃ');
        continue;
      }

      // Consonant
      if (_mmConsonants.containsKey(ch)) {
        final romanCons = _mmConsonants[ch]!;
        i++;
        out.write(romanCons);

        // Medial consonants (ျ y, ြ r, ွ v, ှ h)
        while (i < chars.length) {
          final m = chars[i];
          if (m == '\u103B') {
            out.write('y');
            i++;
          } else if (m == '\u103C') {
            out.write('r');
            i++;
          } else if (m == '\u103D') {
            out.write('v');
            i++;
          } else if (m == '\u103E') {
            out.write('h');
            i++;
          } else {
            break;
          }
        }

        // Virama (\u1039) or Asat (\u103A) suppresses inherent 'a'.
        if (i < chars.length &&
            (chars[i] == '\u1039' || chars[i] == '\u103A')) {
          i++;
          if (i < chars.length && chars[i] == '\u1039') {
            i++;
          }
          continue;
        }

        final (vowel, hasNiggahita, nextIdx) = _readMyanmarVowelCluster(
          chars,
          i,
        );
        i = nextIdx;
        out.write(vowel ?? 'a');
        if (hasNiggahita) out.write('ṃ');
        continue;
      }

      // Whitespace or punctuation
      if (RegExp(r'\s').hasMatch(ch)) {
        out.write(' ');
      }
      i++;
    }

    return _normalizeRoman(out.toString());
  }

  static (String?, bool, int) _readMyanmarVowelCluster(
    List<String> chars,
    int start,
  ) {
    var i = start;
    var hasE = false;
    var hasAa = false;
    String? vowel;
    var hasNiggahita = false;

    while (i < chars.length) {
      final ch = chars[i];
      if (ch == '\u1031') {
        hasE = true;
        i++;
      } else if (ch == '\u102B' || ch == '\u102C') {
        hasAa = true;
        i++;
      } else if (ch == '\u102D') {
        vowel = 'i';
        i++;
      } else if (ch == '\u102E') {
        vowel = 'ī';
        i++;
      } else if (ch == '\u102F') {
        vowel = 'u';
        i++;
      } else if (ch == '\u1030') {
        vowel = 'ū';
        i++;
      } else if (ch == '\u1036') {
        hasNiggahita = true;
        i++;
      } else {
        break;
      }
    }

    if (hasE && hasAa) {
      vowel = 'o';
    } else if (hasE) {
      vowel = 'e';
    } else if (hasAa) {
      vowel = 'ā';
    }

    return (vowel, hasNiggahita, i);
  }

  static String _normalizeRoman(String input) {
    return input
        .toLowerCase()
        .replaceAll('ṁ', 'ṃ')
        .replaceAll('ŋ', 'ṃ')
        .replaceAll('w', 'v')
        .replaceAll(RegExp(r"[^a-zāīūṃṅñṭḍṇḷ\s]"), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Scans a single Pāḷi pāda/line (Myanmar or Roman) into [ChandasSyllable]s.
  static List<ChandasSyllable> scanLine(String input) {
    final roman = myanmarPaliToRoman(input);
    if (roman.isEmpty) return const [];

    final tokens = _tokenizeRoman(roman);
    final vowelIndices = <int>[];
    for (var i = 0; i < tokens.length; i++) {
      if (tokens[i].kind == _TokenKind.vowel) {
        vowelIndices.add(i);
      }
    }
    if (vowelIndices.isEmpty) return const [];

    final syllables = <ChandasSyllable>[];

    for (var vIdx = 0; vIdx < vowelIndices.length; vIdx++) {
      final currentV = vowelIndices[vIdx];
      final prevV = vIdx > 0 ? vowelIndices[vIdx - 1] : -1;
      final nextV = vIdx + 1 < vowelIndices.length
          ? vowelIndices[vIdx + 1]
          : tokens.length;

      int onsetStart;
      if (vIdx == 0) {
        onsetStart = 0;
      } else {
        final betweenCons = <int>[];
        for (var k = prevV + 1; k < currentV; k++) {
          if (tokens[k].kind == _TokenKind.consonant) {
            betweenCons.add(k);
          }
        }
        onsetStart = betweenCons.isEmpty ? currentV : betweenCons.last;
      }

      var hasNiggahita = false;
      var followingConsonants = 0;
      int? firstCodaCons;

      for (var k = currentV + 1; k < nextV; k++) {
        if (tokens[k].kind == _TokenKind.niggahita) {
          hasNiggahita = true;
        } else if (tokens[k].kind == _TokenKind.consonant) {
          followingConsonants++;
          firstCodaCons ??= k;
        }
      }

      final textBuf = StringBuffer();
      for (var k = onsetStart; k <= currentV; k++) {
        if (tokens[k].kind != _TokenKind.niggahita) {
          textBuf.write(tokens[k].text);
        }
      }
      if (hasNiggahita) {
        textBuf.write('ṃ');
      } else if (followingConsonants >= 2 && firstCodaCons != null) {
        textBuf.write(tokens[firstCodaCons].text);
      } else if (vIdx == vowelIndices.length - 1 && followingConsonants >= 1) {
        for (var k = currentV + 1; k < tokens.length; k++) {
          textBuf.write(tokens[k].text);
        }
      }

      final vowelText = tokens[currentV].text;
      final SyllableWeight weight;
      final WeightReason reason;

      if (_longVowels.contains(vowelText)) {
        weight = SyllableWeight.garu;
        reason = WeightReason.longVowel;
      } else if (hasNiggahita) {
        weight = SyllableWeight.garu;
        reason = WeightReason.niggahita;
      } else if (followingConsonants >= 2) {
        weight = SyllableWeight.garu;
        reason = WeightReason.beforeConjunct;
      } else {
        weight = SyllableWeight.lahu;
        reason = WeightReason.shortVowel;
      }

      syllables.add(
        ChandasSyllable(
          text: textBuf.toString(),
          weight: weight,
          reason: reason,
        ),
      );
    }

    return syllables;
  }

  /// Groups syllables into complete 3-syllable [ChandasGana] feet.
  static List<ChandasGana> groupIntoGanas(List<ChandasSyllable> syllables) {
    final ganas = <ChandasGana>[];
    for (var i = 0; i + 2 < syllables.length; i += 3) {
      final pat =
          syllables[i].asciiSymbol +
          syllables[i + 1].asciiSymbol +
          syllables[i + 2].asciiSymbol;
      final gana = ChandasGana.fromPattern(pat);
      if (gana != null) ganas.add(gana);
    }
    return ganas;
  }

  /// Validates a single pāda (1..4) against [meter].
  static MeterLineValidation validateLine(
    String input, {
    required ChandasMeter meter,
    int padaNumber = 1,
    bool allowPadantaGaru = true,
  }) {
    final roman = myanmarPaliToRoman(input);
    final syllables = scanLine(input);
    final ganas = groupIntoGanas(syllables);
    final mismatched = <int>{};
    final issuesMm = <String>[];
    final issuesEn = <String>[];

    if (syllables.isEmpty) {
      return MeterLineValidation(
        meter: meter,
        padaNumber: padaNumber,
        normalizedRoman: roman,
        syllables: syllables,
        ganas: ganas,
        mismatchedIndices: mismatched,
        isValid: false,
        issuesMm: const ['ပါဠိစာသား ထည့်သွင်းပါ။'],
        issuesEn: const ['Please enter a Pāḷi verse line.'],
      );
    }

    if (meter == ChandasMeter.pathyavatta) {
      _validatePathyavatta(
        syllables: syllables,
        padaNumber: padaNumber,
        mismatched: mismatched,
        issuesMm: issuesMm,
        issuesEn: issuesEn,
      );
    } else if (meter == ChandasMeter.upajati) {
      final inda = validateLine(
        input,
        meter: ChandasMeter.indavajira,
        padaNumber: padaNumber,
        allowPadantaGaru: allowPadantaGaru,
      );
      final upenda = validateLine(
        input,
        meter: ChandasMeter.upendavajira,
        padaNumber: padaNumber,
        allowPadantaGaru: allowPadantaGaru,
      );
      if (inda.isValid || upenda.isValid) {
        return MeterLineValidation(
          meter: meter,
          padaNumber: padaNumber,
          normalizedRoman: roman,
          syllables: syllables,
          ganas: ganas,
          mismatchedIndices: const {},
          isValid: true,
          issuesMm: const [],
          issuesEn: const [],
        );
      }
      final closer =
          inda.mismatchedIndices.length <= upenda.mismatchedIndices.length
          ? inda
          : upenda;
      return MeterLineValidation(
        meter: meter,
        padaNumber: padaNumber,
        normalizedRoman: roman,
        syllables: syllables,
        ganas: ganas,
        mismatchedIndices: closer.mismatchedIndices,
        isValid: false,
        issuesMm: closer.issuesMm,
        issuesEn: closer.issuesEn,
      );
    } else if (meter == ChandasMeter.ariya || meter == ChandasMeter.giti) {
      final expectedMorae = switch ((meter, padaNumber)) {
        (ChandasMeter.ariya, 1 || 3) => 12,
        (ChandasMeter.ariya, 2) => 18,
        (ChandasMeter.ariya, 4) => 15,
        (ChandasMeter.giti, 1 || 3) => 12,
        (ChandasMeter.giti, 2 || 4) => 18,
        _ => 12,
      };
      var actualMorae = syllables.fold(0, (sum, s) => sum + s.morae);
      // Allow final syllable anceps (pādanta garu) on even pādas ending in Garu
      if (allowPadantaGaru &&
          padaNumber.isEven &&
          syllables.last.isLahu &&
          actualMorae + 1 == expectedMorae) {
        actualMorae += 1;
      }
      if (actualMorae != expectedMorae) {
        issuesMm.add(
          'ပါဒ ($padaNumber) သည် $expectedMorae မတြာ ဖြစ်ရမည် (ယခု $actualMorae မတြာ)။',
        );
        issuesEn.add(
          'Pāda $padaNumber should have $expectedMorae morae (currently $actualMorae).',
        );
      }
    } else if (meter == ChandasMeter.vetaliya) {
      _validateVetaliya(
        syllables: syllables,
        padaNumber: padaNumber,
        allowPadantaGaru: allowPadantaGaru,
        mismatched: mismatched,
        issuesMm: issuesMm,
        issuesEn: issuesEn,
      );
    } else {
      final expected = meter.fixedPattern!;
      if (syllables.length != expected.length) {
        issuesMm.add(
          'အက္ခရာ ${expected.length} လုံး ရှိရမည် (ယခု ${syllables.length} လုံး)။',
        );
        issuesEn.add(
          'Expected ${expected.length} syllables (currently ${syllables.length}).',
        );
      }
      final compareLen = syllables.length < expected.length
          ? syllables.length
          : expected.length;
      for (var i = 0; i < compareLen; i++) {
        final expChar = expected[i];
        final actualChar = syllables[i].asciiSymbol;
        final isLastExpected = i == expected.length - 1;
        if (actualChar != expChar) {
          if (allowPadantaGaru && isLastExpected && expChar == '+') {
            continue;
          }
          mismatched.add(i);
        }
      }
      if (mismatched.isNotEmpty) {
        final positions = (mismatched.toList()..sort())
            .map((i) => '${i + 1}')
            .join(', ');
        issuesMm.add('အက္ခရာနေရာ ($positions) တွင် ဂရု (+)/လဟု (-) မကိုက်ညီပါ။');
        issuesEn.add('Garu (+)/Lahu (-) mismatch at syllable(s): $positions.');
      }
    }

    return MeterLineValidation(
      meter: meter,
      padaNumber: padaNumber,
      normalizedRoman: roman,
      syllables: syllables,
      ganas: ganas,
      mismatchedIndices: mismatched,
      isValid: issuesMm.isEmpty && mismatched.isEmpty,
      issuesMm: issuesMm,
      issuesEn: issuesEn,
    );
  }

  /// Validates a multi-line stanza (up to 4 pādas separated by newlines or `၊`/`။`/`;`).
  static List<MeterLineValidation> validateStanza(
    String stanza, {
    required ChandasMeter meter,
    bool allowPadantaGaru = true,
  }) {
    final lines = stanza
        .split(RegExp(r'[\n၊။;,]+'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final results = [
      for (var i = 0; i < lines.length; i++)
        validateLine(
          lines[i],
          meter: meter,
          padaNumber: (i % 4) + 1,
          allowPadantaGaru: allowPadantaGaru,
        ),
    ];

    // For Ariyā & Gīti, also accept Vipulā half-verse splits (e.g., 13+17 = 30
    // morae as in Mettasutta) when the paired pādas sum to the required half-verse
    // total (30 for Ariyā 1st half / both Gīti halves; 27 for Ariyā 2nd half).
    if ((meter == ChandasMeter.ariya || meter == ChandasMeter.giti) &&
        results.length >= 2) {
      for (var pairStart = 0; pairStart + 1 < results.length; pairStart += 2) {
        final first = results[pairStart];
        final second = results[pairStart + 1];
        final isFirstHalf = (pairStart % 4) == 0;
        final expectedHalf = (meter == ChandasMeter.ariya && !isFirstHalf)
            ? 27
            : 30;
        var sumMorae = first.totalMorae + second.totalMorae;
        if (allowPadantaGaru &&
            second.syllables.isNotEmpty &&
            second.syllables.last.isLahu &&
            sumMorae + 1 == expectedHalf) {
          sumMorae += 1;
        }
        if (sumMorae == expectedHalf && (!first.isValid || !second.isValid)) {
          results[pairStart] = MeterLineValidation(
            meter: first.meter,
            padaNumber: first.padaNumber,
            normalizedRoman: first.normalizedRoman,
            syllables: first.syllables,
            ganas: first.ganas,
            mismatchedIndices: const {},
            isValid: true,
            issuesMm: const [],
            issuesEn: const [],
          );
          results[pairStart + 1] = MeterLineValidation(
            meter: second.meter,
            padaNumber: second.padaNumber,
            normalizedRoman: second.normalizedRoman,
            syllables: second.syllables,
            ganas: second.ganas,
            mismatchedIndices: const {},
            isValid: true,
            issuesMm: const [],
            issuesEn: const [],
          );
        }
      }
    }

    return results;
  }

  static void _validatePathyavatta({
    required List<ChandasSyllable> syllables,
    required int padaNumber,
    required Set<int> mismatched,
    required List<String> issuesMm,
    required List<String> issuesEn,
  }) {
    final isOdd = padaNumber.isOdd;
    if (syllables.length != 8) {
      issuesMm.add(
        'ပထျာဝတ္တပါဒတိုင်း ၈ လုံး ရှိရမည် (ယခု ${syllables.length} လုံး)။',
      );
      issuesEn.add(
        'Each Pathyāvatta pāda must have 8 syllables (currently ${syllables.length}).',
      );
    }

    if (syllables.length >= 4) {
      final firstGanaPat =
          syllables[1].asciiSymbol +
          syllables[2].asciiSymbol +
          syllables[3].asciiSymbol;
      final firstGana = ChandasGana.fromPattern(firstGanaPat);
      if (firstGana == ChandasGana.sa || firstGana == ChandasGana.na) {
        mismatched.addAll([1, 2, 3]);
        issuesMm.add(
          'အက္ခရာ ၂-၃-၄ သည် ${firstGana!.nameMm} မဖြစ်စေရ (သဂိုဏ်း/နဂိုဏ်း ရှောင်ရမည်)။',
        );
        issuesEn.add(
          'Syllables 2-3-4 must not form ${firstGana.nameEn}-gaṇa (avoid Sa and Na).',
        );
      } else if (!isOdd && firstGana == ChandasGana.ra) {
        mismatched.addAll([1, 2, 3]);
        issuesMm.add(
          'သမပါဒ (၂၊ ၄) ၏ အက္ခရာ ၂-၃-၄ သည် ရဂိုဏ်း (+ - +) မဖြစ်စေရ။',
        );
        issuesEn.add(
          'In even pādas (2 & 4), syllables 2-3-4 must not form Ra-gaṇa (+ - +).',
        );
      }
    }

    if (syllables.length >= 7) {
      final expectedCadence = isOdd ? '-++' : '-+-';
      final cadenceWrong = <int>[];
      for (var k = 0; k < 3; k++) {
        if (syllables[4 + k].asciiSymbol != expectedCadence[k]) {
          cadenceWrong.add(4 + k);
        }
      }
      if (cadenceWrong.isNotEmpty) {
        mismatched.addAll(cadenceWrong);
        if (isOdd) {
          issuesMm.add(
            'ဝိသမပါဒ ($padaNumber) ၏ အက္ခရာ ၅-၆-၇ သည် ယဂိုဏ်း (- + +) ဖြစ်ရမည်။',
          );
          issuesEn.add(
            'Odd pāda $padaNumber syllables 5-6-7 must form Ya-gaṇa (- + +).',
          );
        } else {
          issuesMm.add(
            'သမပါဒ ($padaNumber) ၏ အက္ခရာ ၅-၆-၇ သည် ဇဂိုဏ်း (- + -) ဖြစ်ရမည်။',
          );
          issuesEn.add(
            'Even pāda $padaNumber syllables 5-6-7 must form Ja-gaṇa (- + -).',
          );
        }
      }
    }
  }

  static void _validateVetaliya({
    required List<ChandasSyllable> syllables,
    required int padaNumber,
    required bool allowPadantaGaru,
    required Set<int> mismatched,
    required List<String> issuesMm,
    required List<String> issuesEn,
  }) {
    final expectedOpeningMorae = padaNumber.isOdd ? 6 : 8;
    // Vetālīya cadence = Ra (+ - +) + Lahu (-) + Garu (+) = 5 syllables (8 morae)
    if (syllables.length < 6) {
      issuesMm.add('ဝေတာလီပါဒသည် အနည်းဆုံး အက္ခရာ ၆ လုံး ရှိရမည်။');
      issuesEn.add('A Vetālīya pāda needs at least 6 syllables.');
      return;
    }

    final cadenceStart = syllables.length - 5;
    final opening = syllables.sublist(0, cadenceStart);
    final openingMorae = opening.fold(0, (sum, s) => sum + s.morae);

    if (openingMorae != expectedOpeningMorae) {
      issuesMm.add(
        'ပါဒ ($padaNumber) အစပိုင်းသည် $expectedOpeningMorae မတြာ ဖြစ်ရမည် (ယခု $openingMorae မတြာ)။',
      );
      issuesEn.add(
        'Pāda $padaNumber opening should have $expectedOpeningMorae morae (currently $openingMorae).',
      );
    }

    // Even pāda must not have 6 consecutive lahus in the opening
    if (padaNumber.isEven && opening.length >= 6) {
      var consecutiveLahu = 0;
      for (final s in opening) {
        if (s.isLahu) {
          consecutiveLahu++;
          if (consecutiveLahu >= 6) {
            issuesMm.add('သမပါဒအစ၌ လဟု (-) ၆ လုံး ဆက်တိုက် မဖြစ်စေရ။');
            issuesEn.add('Even pāda opening must not have 6 consecutive lahus.');
            break;
          }
        } else {
          consecutiveLahu = 0;
        }
      }
    }

    const expectedCadence = '+-+-+';
    for (var k = 0; k < 5; k++) {
      final idx = cadenceStart + k;
      final isLast = k == 4;
      if (syllables[idx].asciiSymbol != expectedCadence[k]) {
        if (allowPadantaGaru && isLast && expectedCadence[k] == '+') continue;
        mismatched.add(idx);
      }
    }
    if (mismatched.isNotEmpty) {
      issuesMm.add('နောက်ဆုံး ၅ လုံးသည် ရ-ဂိုဏ်း (+ - +) နှင့် လ-ဂ (- +) ဖြစ်ရမည်။');
      issuesEn.add('Final 5 syllables must form Ra (+ - +) + Lahu (-) + Garu (+).');
    }
  }

  static List<_PhoneticToken> _tokenizeRoman(String roman) {
    final tokens = <_PhoneticToken>[];
    final chars = roman.runes.map(String.fromCharCode).toList(growable: false);
    var i = 0;
    while (i < chars.length) {
      final ch = chars[i];
      if (ch == ' ') {
        i++;
        continue;
      }
      if (ch == 'ṃ') {
        tokens.add(const _PhoneticToken(_TokenKind.niggahita, 'ṃ'));
        i++;
        continue;
      }
      if (_allVowels.contains(ch)) {
        tokens.add(_PhoneticToken(_TokenKind.vowel, ch));
        i++;
        continue;
      }
      if (i + 1 < chars.length) {
        final pair = '$ch${chars[i + 1]}';
        if (_aspiratedConsonants.contains(pair)) {
          tokens.add(_PhoneticToken(_TokenKind.consonant, pair));
          i += 2;
          continue;
        }
      }
      if (_singleConsonants.contains(ch)) {
        tokens.add(_PhoneticToken(_TokenKind.consonant, ch));
        i++;
        continue;
      }
      i++;
    }
    return tokens;
  }
}

enum _TokenKind { vowel, consonant, niggahita }

class _PhoneticToken {
  final _TokenKind kind;
  final String text;

  const _PhoneticToken(this.kind, this.text);
}
