import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:palimala/widgets/announcement_body_text.dart';

void main() {
  group('AnnouncementBodyText', () {
    test('extracts unique https URLs and strips trailing punctuation', () {
      const sample =
          'App အသစ်: https://play.google.com/store/apps/details?id=com.palimala.app။ '
          'သတင်း: https://letslearnenglishinburmese-hue.github.io/palimala/privacy-policy.html, '
          'repeat https://play.google.com/store/apps/details?id=com.palimala.app.';
      final urls = AnnouncementBodyText.extractHttpsUrls(sample);
      expect(urls, [
        'https://play.google.com/store/apps/details?id=com.palimala.app',
        'https://letslearnenglishinburmese-hue.github.io/palimala/privacy-policy.html',
      ]);
      expect(AnnouncementBodyText.isPlayStoreUrl(urls.first), isTrue);
      expect(AnnouncementBodyText.isPlayStoreUrl(urls.last), isFalse);
    });

    testWidgets('shows Play Store Open and Copy buttons when URL present', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AnnouncementBodyText(
              isMyanmar: true,
              text:
                  'နောက်ဆုံးဗားရှင်း: https://play.google.com/store/apps/details?id=com.palimala.app',
            ),
          ),
        ),
      );
      expect(find.text('Play Store ဖွင့်ရန်'), findsOneWidget);
      expect(find.text('Copy ကူးရန်'), findsOneWidget);
    });

    testWidgets('shows generic Open Link button for non-Play URLs', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AnnouncementBodyText(
              isMyanmar: false,
              text: 'Read more at https://example.com/pali-app',
            ),
          ),
        ),
      );
      expect(find.text('Open Link'), findsOneWidget);
      expect(find.text('Copy Link'), findsOneWidget);
    });

    testWidgets('hides action buttons when no URL is in the body', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AnnouncementBodyText(
              isMyanmar: true,
              text: 'မင်္ဂလာပါ ဓမ္မမိတ်ဆွေများ',
            ),
          ),
        ),
      );
      expect(find.text('Open Link'), findsNothing);
      expect(find.text('Copy ကူးရန်'), findsNothing);
    });
  });
}
