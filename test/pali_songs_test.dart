import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:palimala/main.dart' show AppLanguage;
import 'package:palimala/models/pali_song_models.dart';
import 'package:palimala/screens/pali_songs_hub_screen.dart';
import 'package:palimala/services/pali_songs_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('assets/pali_songs_manifest.json parses cleanly with valid timestamps', () {
    final file = File('assets/pali_songs_manifest.json');
    expect(file.existsSync(), isTrue);

    final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final manifest = PaliSongsManifest.fromJson(decoded);
    expect(manifest.songs.length, greaterThanOrEqualTo(3));

    for (final song in manifest.songs) {
      expect(song.id, isNotEmpty);
      expect(song.audioUrl, startsWith('https://pub-20dcb75baa7b42d7b9456f9816825fca.r2.dev/'));
      expect(song.lyrics, isNotEmpty);
      expect(song.keyPatterns, isNotEmpty);

      var previousStart = -1;
      for (final line in song.lyrics) {
        expect(line.startMs, greaterThanOrEqualTo(previousStart));
        expect(line.endMs, greaterThan(line.startMs));
        expect(line.paliMm, isNotEmpty);
        expect(line.paliRoman, isNotEmpty);
        expect(line.meaningMm, isNotEmpty);
        expect(line.meaningEn, isNotEmpty);
        previousStart = line.startMs;
      }
    }

    final firstSong = manifest.songs.first;
    expect(firstSong.id, 'suppabhatam_mitta');
    expect(firstSong.level, 1);
    expect(firstSong.theme, PaliSongTheme.dailyLife);
    expect(
      firstSong.lyrics.first.containsPosition(const Duration(milliseconds: 14000)),
      isTrue,
    );
    expect(
      firstSong.lyrics.first.containsPosition(const Duration(milliseconds: 5000)),
      isFalse,
    );

    final secondSong = manifest.songs[1];
    expect(secondSong.id, 'sayam_tam_sarami');
    expect(secondSong.level, 2);
    expect(secondSong.theme, PaliSongTheme.loveLonging);

    final thirdSong = manifest.songs[2];
    expect(thirdSong.id, 'tvam_mama_dipo');
    expect(thirdSong.level, 2);
    expect(thirdSong.theme, PaliSongTheme.loveLonging);
  });

  testWidgets('PaliSongsHubScreen renders pilot song and filters by level', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() => PaliSongsService.loadManifest());
    await tester.pumpWidget(
      MaterialApp(
        home: PaliSongsHubScreen(
          currentLang: AppLanguage.myanmar,
          onLanguageToggle: () {},
          savedWords: const {},
          onSavedWordToggle: (_) {},
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.textContaining('သုပ္ပဘာတံ'), findsOneWidget);
    expect(find.textContaining('သာယံ တံ သရာမိ'), findsOneWidget);
    expect(find.textContaining('တွံ မမ ဒီပေါ'), findsOneWidget);

    // Filtering to Level 2 should show only the Level 2 songs
    await tester.tap(find.text('အဆင့် ၂'));
    await tester.pumpAndSettle();
    expect(find.textContaining('သုပ္ပဘာတံ'), findsNothing);
    expect(find.textContaining('သာယံ တံ သရာမိ'), findsOneWidget);
    expect(find.textContaining('တွံ မမ ဒီပေါ'), findsOneWidget);

    // Filtering to Level 3 should show empty state
    await tester.tap(find.text('အဆင့် ၃'));
    await tester.pumpAndSettle();
    expect(find.textContaining('သာယံ တံ သရာမိ'), findsNothing);
    expect(find.text('အားလုံးပြန်ပြရန်'), findsOneWidget);
  });
}
