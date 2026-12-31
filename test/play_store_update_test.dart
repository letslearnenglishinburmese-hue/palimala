import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:palimala/remote_app_config.dart';
import 'package:palimala/services/play_store_update_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AppUpdateOptions parsing', () {
    test('parses valid config and rejects non-https URL or negative code', () {
      final parsed = AppUpdateOptions.parse({
        'latestVersionCode': 14,
        'latestVersionName': '1.0.13',
        'minSupportedVersionCode': 10,
        'playStoreUrl':
            'https://play.google.com/store/apps/details?id=com.palimala.app',
        'notesMm': 'စတစ်ကာအသစ်များ',
        'notesEn': 'New stickers',
      });
      expect(parsed.latestVersionCode, 14);
      expect(parsed.latestVersionName, '1.0.13');
      expect(parsed.minSupportedVersionCode, 10);
      expect(parsed.notesMm, 'စတစ်ကာအသစ်များ');

      expect(
        () => AppUpdateOptions.parse({'playStoreUrl': 'http://example.com'}),
        throwsFormatException,
      );
      expect(
        () => AppUpdateOptions.parse({'latestVersionCode': -1}),
        throwsFormatException,
      );
    });
  });

  group('PlayStoreUpdateService evaluation', () {
    test('parses build number from version string', () {
      expect(PlayStoreUpdateService.parseBuildNumber('1.0.12+13'), 13);
      expect(PlayStoreUpdateService.parseBuildNumber('2.0.0'), 0);
    });

    test('returns null when installed app is up to date', () async {
      const cfg = AppUpdateOptions(
        latestVersionCode: 13,
        latestVersionName: '1.0.12',
        minSupportedVersionCode: 1,
      );
      final prompt = await PlayStoreUpdateService.evaluateRemoteUpdate(
        config: cfg,
        installedVersionCode: 13,
      );
      expect(prompt, isNull);
    });

    test('returns optional update prompt and respects 24h snooze', () async {
      const cfg = AppUpdateOptions(
        latestVersionCode: 14,
        latestVersionName: '1.0.13',
        minSupportedVersionCode: 10,
        notesMm: 'အပ်ဒိတ်အသစ်',
        notesEn: 'New update',
      );
      final first = await PlayStoreUpdateService.evaluateRemoteUpdate(
        config: cfg,
        installedVersionCode: 13,
      );
      expect(first, isNotNull);
      expect(first!.isForceUpdate, isFalse);

      await PlayStoreUpdateService.snoozeOptionalUpdate(14);
      final snoozed = await PlayStoreUpdateService.evaluateRemoteUpdate(
        config: cfg,
        installedVersionCode: 13,
      );
      expect(snoozed, isNull);

      final afterDay = await PlayStoreUpdateService.evaluateRemoteUpdate(
        config: cfg,
        installedVersionCode: 13,
        now: DateTime.now().add(const Duration(hours: 25)),
      );
      expect(afterDay, isNotNull);
    });

    test('never snoozes mandatory force updates', () async {
      const cfg = AppUpdateOptions(
        latestVersionCode: 15,
        latestVersionName: '1.0.14',
        minSupportedVersionCode: 14,
      );
      await PlayStoreUpdateService.snoozeOptionalUpdate(15);
      final prompt = await PlayStoreUpdateService.evaluateRemoteUpdate(
        config: cfg,
        installedVersionCode: 13,
      );
      expect(prompt, isNotNull);
      expect(prompt!.isForceUpdate, isTrue);
    });
  });

  group('PlayStoreUpdateDialog', () {
    testWidgets('shows Later button for optional update', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayStoreUpdateDialog(
              isMyanmar: true,
              prompt: PlayStoreUpdatePrompt(
                installedVersionCode: 13,
                latestVersionCode: 14,
                latestVersionName: '1.0.13',
                isForceUpdate: false,
                playStoreUrl: AppUpdateOptions.defaultPlayStoreUrl,
                notesMm: 'စတစ်ကာအသစ်များ ပါဝင်ပါသည်။',
                notesEn: 'Includes new stickers.',
              ),
            ),
          ),
        ),
      );
      expect(find.text('ဗားရှင်းအသစ် ထွက်ပါပြီ'), findsOneWidget);
      expect(find.text('နောက်မှ'), findsOneWidget);
      expect(find.text('အပ်ဒိတ် လုပ်ရန်'), findsOneWidget);
      expect(find.text('စတစ်ကာအသစ်များ ပါဝင်ပါသည်။'), findsOneWidget);
    });

    testWidgets('hides Later button for force update', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayStoreUpdateDialog(
              isMyanmar: false,
              prompt: PlayStoreUpdatePrompt(
                installedVersionCode: 10,
                latestVersionCode: 14,
                latestVersionName: '1.0.13',
                isForceUpdate: true,
                playStoreUrl: AppUpdateOptions.defaultPlayStoreUrl,
                notesMm: '',
                notesEn: 'Critical security fix.',
              ),
            ),
          ),
        ),
      );
      expect(find.text('Update Required'), findsOneWidget);
      expect(find.text('Later'), findsNothing);
      expect(find.text('Update Now'), findsOneWidget);
      expect(find.text('Critical security fix.'), findsOneWidget);
    });
  });
}
