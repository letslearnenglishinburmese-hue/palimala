import 'package:flutter_test/flutter_test.dart';
import 'package:palimala/services/pali_chandas_engine.dart';

void main() {
  group('PaliChandasEngine — Garu (+) & Lahu (-) scanning', () {
    test('scans basic Roman words with short, long, niggahita, and conjuncts', () {
      expect(
        PaliChandasEngine.scanLine('muni').map((s) => s.asciiSymbol).join(),
        '--',
      );
      expect(
        PaliChandasEngine.scanLine('dānaṃ').map((s) => s.asciiSymbol).join(),
        '++',
      );
      expect(
        PaliChandasEngine.scanLine('dhammo').map((s) => s.asciiSymbol).join(),
        '++',
      );
      expect(
        PaliChandasEngine.scanLine('buddhassa').map((s) => s.asciiSymbol).join(),
        '++-',
      );
      expect(
        PaliChandasEngine.scanLine('sugato').map((s) => s.asciiSymbol).join(),
        '--+',
      );
      expect(
        PaliChandasEngine.scanLine('nibbānaṃ').map((s) => s.asciiSymbol).join(),
        '+++',
      );
    });

    test('scans Myanmar-script Pāḷi identically to Roman Pāḷi', () {
      expect(
        PaliChandasEngine.scanLine('မုနိ').map((s) => s.asciiSymbol).join(),
        '--',
      );
      expect(
        PaliChandasEngine.scanLine('ဓမ္မော').map((s) => s.asciiSymbol).join(),
        '++',
      );
      expect(
        PaliChandasEngine.scanLine('ဗုဒ္ဓဿ').map((s) => s.asciiSymbol).join(),
        '++-',
      );
      expect(
        PaliChandasEngine.scanLine('ဧဝံ မေ သုတံ').map((s) => s.asciiSymbol).join(),
        '+++-+',
      );
      expect(
        PaliChandasEngine.scanLine('မနောပုဗ္ဗင်္ဂမာ ဓမ္မာ')
            .map((s) => s.asciiSymbol)
            .join(),
        PaliChandasEngine.scanLine('Manopubbaṅgamā dhammā')
            .map((s) => s.asciiSymbol)
            .join(),
      );
    });

    test('identifies all 8 classical Gaṇas accurately', () {
      expect(
        PaliChandasEngine.groupIntoGanas(PaliChandasEngine.scanLine('sabbaññū')),
        [ChandasGana.ma],
      );
      expect(
        PaliChandasEngine.groupIntoGanas(PaliChandasEngine.scanLine('namo te')),
        [ChandasGana.ya],
      );
      expect(
        PaliChandasEngine.groupIntoGanas(PaliChandasEngine.scanLine('pāramī')),
        [ChandasGana.ra],
      );
      expect(
        PaliChandasEngine.groupIntoGanas(PaliChandasEngine.scanLine('sugato')),
        [ChandasGana.sa],
      );
      expect(
        PaliChandasEngine.groupIntoGanas(PaliChandasEngine.scanLine('buddhassa')),
        [ChandasGana.ta],
      );
      expect(
        PaliChandasEngine.groupIntoGanas(PaliChandasEngine.scanLine('mahanta')),
        [ChandasGana.ja],
      );
      expect(
        PaliChandasEngine.groupIntoGanas(PaliChandasEngine.scanLine('vandati')),
        [ChandasGana.bha],
      );
      expect(
        PaliChandasEngine.groupIntoGanas(PaliChandasEngine.scanLine('kamala')),
        [ChandasGana.na],
      );
    });
  });

  group('PaliChandasEngine — Meter validation', () {
    test('validates Maṅgalasutta & Dhammapada Pathyāvatta verses', () {
      final mangala = PaliChandasEngine.validateStanza(
        'အသေဝနာ စ ဗာလာနံ၊\nပဏ္ဍိတာနဉ္စ သေဝနာ။\nပူဇာ စ ပူဇနေယျာနံ၊\nဧတံ မင်္ဂလမုတ္တမံ။',
        meter: ChandasMeter.pathyavatta,
      );
      expect(mangala.length, 4);
      for (final r in mangala) {
        expect(r.isValid, isTrue, reason: 'Pāda ${r.padaNumber}: ${r.issuesEn}');
      }
    });

    test('flags broken Pathyāvatta cadence and syllable count', () {
      final wrong = PaliChandasEngine.validateLine(
        'Manopubbaṅgamā muni',
        meter: ChandasMeter.pathyavatta,
        padaNumber: 1,
      );
      expect(wrong.isValid, isFalse);
      expect(wrong.mismatchedIndices, isNotEmpty);
    });

    test('validates 11, 12, 13, 14, and 21-syllable classical metres', () {
      expect(
        PaliChandasEngine.validateLine(
          'ယံ ဒုန္နိမိတ္တံ အဝမင်္ဂလဉ္စ။',
          meter: ChandasMeter.indavajira,
        ).isValid,
        isTrue,
      );
      expect(
        PaliChandasEngine.validateLine(
          'ဥပေတပုညော ဝရဗောဓိမူလေ။',
          meter: ChandasMeter.upendavajira,
        ).isValid,
        isTrue,
      );
      expect(
        PaliChandasEngine.validateLine(
          'ရာဂဝိရာဂမနေဇမသောကံ။',
          meter: ChandasMeter.dodhaka,
        ).isValid,
        isTrue,
      );
      expect(
        PaliChandasEngine.validateLine(
          'တထာဂတော ယော ကရုဏာကရော ကရော။',
          meter: ChandasMeter.vamsattha,
        ).isValid,
        isTrue,
      );
      expect(
        PaliChandasEngine.validateLine(
          'မဂ္ဂင်္ဂနာဝံ မုနိဒက္ခနာဝိကော။',
          meter: ChandasMeter.indavamsa,
        ).isValid,
        isTrue,
      );
      expect(
        PaliChandasEngine.validateLine(
          'ပဌမံ သကလက္ခဏမေကပဒံ။',
          meter: ChandasMeter.totaka,
        ).isValid,
        isTrue,
      );
      expect(
        PaliChandasEngine.validateLine(
          'အသင်္ခတံ သိဝမမတံ သုဒုဒ္ဒသံ။',
          meter: ChandasMeter.rucira,
        ).isValid,
        isTrue,
      );
      expect(
        PaliChandasEngine.validateLine(
          'သေဋ္ဌံ တိလောကမဟိတံ အဘိဝန္ဒိယဂ္ဂံ။',
          meter: ChandasMeter.vasantatilaka,
        ).isValid,
        isTrue,
      );
      expect(
        PaliChandasEngine.validateLine(
          'ယေ သန္တာ သန္တစိတ္တာ တိသရဏ သရဏာ ဧတ္ထ လောကန္တရေ ဝါ။',
          meter: ChandasMeter.saddhara,
        ).isValid,
        isTrue,
      );
    });

    test('validates Mattāvutti metres: Ariyā, Gīti, and Vetālīya', () {
      final ariya = PaliChandasEngine.validateStanza(
        'Karuṇāsītalahadayaṃ,\npaññāpajjotavihatamohatamaṃ.\nSanarāmaralokagaruṃ,\nvande sugataṃ gativimuttaṃ.',
        meter: ChandasMeter.ariya,
      );
      expect(ariya.length, 4);
      for (final r in ariya) {
        expect(r.isValid, isTrue, reason: 'Ariyā pāda ${r.padaNumber}: ${r.issuesEn}');
      }

      final giti = PaliChandasEngine.validateStanza(
        'Karaṇīyamatthakusalena,\nyantaṃ santaṃ padaṃ abhisamecca.\nSakko ujū ca suhujū cā,\nsuvaco cassa mudu anatimānī.',
        meter: ChandasMeter.giti,
      );
      expect(giti.length, 4);
      for (final r in giti) {
        expect(r.isValid, isTrue, reason: 'Gīti pāda ${r.padaNumber}: ${r.issuesEn}');
      }

      final vetaliya = PaliChandasEngine.validateStanza(
        'Udakaṃ hi nayanti nettikā,\nusukārā namayanti tejanaṃ.\nDāruṃ namayanti tacchakā,\nattānaṃ damayanti paṇḍitā.',
        meter: ChandasMeter.vetaliya,
      );
      expect(vetaliya.length, 4);
      for (final r in vetaliya) {
        expect(r.isValid, isTrue, reason: 'Vetālīya pāda ${r.padaNumber}: ${r.issuesEn}');
      }
    });
  });
}
