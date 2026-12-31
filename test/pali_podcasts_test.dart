import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:palimala/main.dart' show AppLanguage;
import 'package:palimala/models/pali_podcast_models.dart';
import 'package:palimala/screens/pali_podcast_player_screen.dart';
import 'package:palimala/screens/pali_podcasts_hub_screen.dart';
import 'package:palimala/services/pali_podcasts_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('assets/pali_podcasts_manifest.json parses cleanly with valid data', () {
    final file = File('assets/pali_podcasts_manifest.json');
    expect(file.existsSync(), isTrue);

    final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final manifest = PaliPodcastsManifest.fromJson(decoded);
    expect(manifest.episodes.length, equals(6));
    expect(manifest.episodes.where((e) => e.level == 1).length, equals(2));
    expect(manifest.episodes.where((e) => e.level == 2).length, equals(2));
    expect(manifest.episodes.where((e) => e.level == 3).length, equals(2));
    expect(
      manifest.episodes.every((e) => e.voiceType == PaliPodcastVoiceType.ai),
      isTrue,
    );

    for (final ep in manifest.episodes) {
      expect(ep.id, isNotEmpty);
      expect(ep.speakers.length, greaterThanOrEqualTo(2));
      expect(ep.transcript, isNotEmpty);
      expect(ep.vocab, isNotEmpty);
      expect(ep.quiz, isNotEmpty);

      var previousStart = -1;
      for (final line in ep.transcript) {
        expect(line.startMs, greaterThanOrEqualTo(previousStart));
        expect(line.endMs, greaterThan(line.startMs));
        expect(line.paliMm, isNotEmpty);
        expect(line.paliRoman, isNotEmpty);
        expect(line.meaningMm, isNotEmpty);
        expect(line.meaningEn, isNotEmpty);
        expect(ep.speakerById(line.speakerId), isNotNull);
        previousStart = line.startMs;
      }

      for (final q in ep.quiz) {
        expect(q.optionsMm.length, greaterThanOrEqualTo(2));
        expect(q.optionsEn.length, equals(q.optionsMm.length));
        expect(q.correctIndex, inInclusiveRange(0, q.optionsMm.length - 1));
      }
    }
  });

  testWidgets(
    'PaliPodcastsHubScreen switches AI vs Human voice tabs and filters levels',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      PaliPodcastsService.resetMemoryCache();
      await tester.runAsync(() => PaliPodcastsService.loadManifest());

      await tester.pumpWidget(
        MaterialApp(
          home: PaliPodcastsHubScreen(
            currentLang: AppLanguage.myanmar,
            onLanguageToggle: () {},
            savedWords: const {},
            onSavedWordToggle: (_) {},
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(find.text('နံနက်ခင်း နှုတ်ဆက်ခြင်း'), findsOneWidget);
      expect(find.text('AI အသံ (6)'), findsOneWidget);
      expect(find.text('လူသားအစစ်အသံ (0)'), findsOneWidget);

      // Switch to Human Voice tab -> Coming Soon state
      await tester.tap(find.text('လူသားအစစ်အသံ (0)'));
      await tester.pumpAndSettle();
      expect(find.text('လူသားအစစ်အသံများ မကြာမီ လာမည်'), findsOneWidget);

      // Switch back to AI Voice tab and filter to Level 2
      await tester.tap(find.text('AI အသံ (6)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('အလယ်အလတ် (၂)'));
      await tester.pumpAndSettle();
      expect(find.text('နံနက်ခင်း နှုတ်ဆက်ခြင်း'), findsNothing);
      expect(find.text('တောကျောင်းခရီးစဉ် အတွေ့အကြုံ'), findsOneWidget);
      expect(find.text('စာအုပ်ကောင်းနှင့် ကလျာဏမိတ်ဆွေ'), findsOneWidget);
    },
  );

  testWidgets(
    'PaliPodcastPlayerScreen supports same-level skip, loop cycle, listening mode & quiz',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      PaliPodcastsService.resetMemoryCache();
      final manifest = await tester.runAsync(
        () => PaliPodcastsService.loadManifest(),
      );
      final level3Playlist =
          manifest!.episodes.where((e) => e.level == 3).toList();
      final ep = level3Playlist.first; // ep_adv_01

      await tester.pumpWidget(
        MaterialApp(
          home: PaliPodcastPlayerScreen(
            episode: ep,
            playlist: level3Playlist,
            currentLang: AppLanguage.myanmar,
            onLanguageToggle: () {},
            savedWords: const {},
            onSavedWordToggle: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Same-level strip shows 1 / 2 and allows skipping to next episode
      expect(find.text('အဆင့်တူ အခန်း 1 / 2'), findsOneWidget);
      expect(find.textContaining('အာဝုသော သုမေဓ'), findsOneWidget);

      // Cycle playback mode (Normal -> Loop Episode)
      await tester.tap(find.byKey(const Key('podcast_playback_mode_btn')));
      await tester.pumpAndSettle();
      expect(find.textContaining('တစ်ခန်းလုံး ကျော့'), findsOneWidget);

      // Skip to Next Episode in same level (ep_adv_02)
      await tester.tap(find.byKey(const Key('podcast_next_episode_btn')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('အဆင့်တူ အခန်း 2 / 2'), findsOneWidget);
      expect(find.text('သတိတရားနှင့် နေ့စဉ်ဘဝ'), findsOneWidget);

      // Skip back to Previous Episode (ep_adv_01)
      await tester.tap(find.byKey(const Key('podcast_prev_episode_btn')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('အဆင့်တူ အခန်း 1 / 2'), findsOneWidget);

      // Toggle Listening Only mode and reveal again
      await tester.tap(find.text('စာတန်းဖျောက်'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('နားထောင်စွမ်းရည် လေ့ကျင့်မှု Mode'), findsOneWidget);

      await tester.tap(find.text('စာတန်း ပြန်ဖွင့်ကြည့်ရန်'));
      await tester.pump(const Duration(milliseconds: 250));

      // Switch to Quiz tab and answer question 1
      await tester.tap(find.text('Quiz (3)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('ဒုက္ခ (ဆင်းရဲဒုက္ခ)'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.textContaining('တဒါ ဒုက္ခမေဝ ဝဍ္ဎတိ'), findsOneWidget);
    },
  );
}
