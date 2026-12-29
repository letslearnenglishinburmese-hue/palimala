import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:palimala/services/pali_chat_service.dart';
import 'package:palimala/services/pali_game_level_engine.dart';
import 'package:palimala/services/pali_sticker_service.dart';
import 'package:palimala/widgets/offline_status_banner.dart';
import 'package:palimala/widgets/pali_sticker_bubble.dart';

void main() {
  group('Level 29 alternate sentence orders', () {
    test('accepts both canonical and alternate Myanmar Pāḷi order', () {
      expect(
        isAcceptedSentenceOrder(
          'ဣဒံ မဟန္တံ ဂေဟံ ဟောတိ။',
          'ဣဒံ မဟန္တံ ဂေဟံ ဟောတိ။',
        ),
        isTrue,
      );
      expect(
        isAcceptedSentenceOrder(
          'ဣဒံ ဂေဟံ မဟန္တံ ဟောတိ။',
          'ဣဒံ မဟန္တံ ဂေဟံ ဟောတိ။',
        ),
        isTrue,
      );
      expect(
        isAcceptedSentenceOrder(
          'ဟောတိ။ ဂေဟံ မဟန္တံ ဣဒံ',
          'ဣဒံ မဟန္တံ ဂေဟံ ဟောတိ။',
        ),
        isFalse,
      );
    });

    test('accepts both canonical and alternate Roman Pāḷi order', () {
      expect(
        isAcceptedSentenceOrder(
          'Idaṃ gehaṃ mahantaṃ hoti.',
          'Idaṃ mahantaṃ gehaṃ hoti.',
        ),
        isTrue,
      );
      expect(
        isAcceptedSentenceOrder(
          'hoti. Idaṃ gehaṃ mahantaṃ',
          'Idaṃ mahantaṃ gehaṃ hoti.',
        ),
        isFalse,
      );
    });
  });

  group('PaliStickerService', () {
    test('built-in stickers contain requested Pāḷi wording', () {
      expect(PaliStickerService.findById('sundaram')?.paliMm, 'သုန္ဒရံ!');
      expect(
        PaliStickerService.findById('atisundaram')?.paliMm,
        'အတိသုန္ဒရံ!',
      );
      expect(
        PaliStickerService.findById('bahupakaro')?.paliMm,
        'ဗဟုပကာရော!',
      );
      expect(PaliStickerService.findById('khamatha')?.paliMm, 'ခမထ!');
      expect(
        PaliStickerService.findById('puna_passama')?.paliMm,
        'ပုန ပဿာမ!',
      );
      expect(
        PaliStickerService.findById('suppabhatam')?.paliMm,
        'သုပ္ပဘာတံ!',
      );
      expect(
        PaliStickerService.findById('subhamajjhanham')?.paliMm,
        'သုဘမဇ္ဈနှံ!',
      );
      expect(
        PaliStickerService.findById('subhasayanham')?.paliMm,
        'သုဘသာယနှံ!',
      );
      expect(
        PaliStickerService.findById('subharatti')?.paliMm,
        'သုဘရတ္တိ!',
      );
    });

    test('remote sticker URL includes version query for cache busting', () {
      final sadhu = PaliStickerService.findById('sadhu')!;
      final url = PaliStickerService.remoteUrlFor(sadhu);
      expect(url, contains('/pali_core_v1/sadhu.webp?v='));
    });
  });

  group('Extracted chat models', () {
    test('computePaliEffectiveYears adds elapsed calendar years safely', () {
      final nowYear = DateTime.now().year;
      expect(computePaliEffectiveYears(25, nowYear - 3), 28);
      expect(computePaliEffectiveYears(null, nowYear - 3), isNull);
      expect(computePaliEffectiveYears(25, null), 25);
    });

    test('FriendRelation directional helpers work accurately', () {
      final now = DateTime.now();
      final rel = FriendRelation(
        pairId: 'a_b',
        participants: const ['a', 'b'],
        fromUid: 'a',
        toUid: 'b',
        status: 'pending',
        createdAt: now,
        updatedAt: now,
      );
      expect(rel.isIncomingFor('b'), isTrue);
      expect(rel.isOutgoingFor('a'), isTrue);
      expect(rel.isAccepted, isFalse);
      expect(rel.otherUid('a'), 'b');
      expect(rel.otherUid('b'), 'a');
    });
  });

  group('UI polish widgets', () {
    testWidgets('ViberStickerCaption renders MM and Roman labels cleanly', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                ViberStickerCaption(
                  text: 'သာဓု! သာဓု!',
                  stickerId: 'sadhu',
                ),
                ViberStickerCaption(
                  text: 'Sādhu! Sādhu!',
                  stickerId: 'sadhu',
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.text('သာဓု! သာဓု!'), findsWidgets);
      expect(find.text('Sādhu! Sādhu!'), findsWidgets);
    });

    testWidgets('OfflineStatusBanner builds safely in tests', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OfflineStatusBanner(isMyanmar: true),
          ),
        ),
      );
      expect(find.byType(OfflineStatusBanner), findsOneWidget);
    });
  });
}
