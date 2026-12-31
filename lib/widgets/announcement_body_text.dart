import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/haptic_service.dart';

/// Displays an announcement body with selectable text, tappable `https://`
/// links, and sleek per-link **Open** (Play Store–aware) + **Copy** buttons.
class AnnouncementBodyText extends StatefulWidget {
  final String text;
  final bool isMyanmar;
  final TextStyle? style;

  const AnnouncementBodyText({
    super.key,
    required this.text,
    required this.isMyanmar,
    this.style,
  });

  static final RegExp _urlRegex = RegExp(
    r'https://[^\s<>"\u200B-\u200D\uFEFF]+',
    caseSensitive: false,
  );

  /// Strips trailing sentence punctuation commonly glued after URLs.
  static String _trimTrailingPunctuation(String raw) {
    var s = raw;
    while (s.isNotEmpty) {
      final last = s[s.length - 1];
      if ('.,;:!?)]}။၊'.contains(last)) {
        s = s.substring(0, s.length - 1);
      } else {
        break;
      }
    }
    return s;
  }

  /// Extracts unique sanitized `https://` URLs from [text] in appearance order.
  static List<String> extractHttpsUrls(String text) {
    final seen = <String>{};
    final urls = <String>[];
    for (final match in _urlRegex.allMatches(text)) {
      final clean = _trimTrailingPunctuation(match.group(0) ?? '');
      if (clean.length > 8 && seen.add(clean)) {
        urls.add(clean);
      }
    }
    return urls;
  }

  static bool isPlayStoreUrl(String url) {
    final uri = Uri.tryParse(url);
    return uri != null &&
        uri.host.toLowerCase() == 'play.google.com' &&
        uri.path.startsWith('/store/apps/details') &&
        (uri.queryParameters['id']?.isNotEmpty ?? false);
  }

  static Future<void> openUrl(BuildContext context, String rawUrl, bool isMm) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || uri.scheme != 'https') return;
    HapticService.light();

    // Open Play Store links directly in the native Play Store app when possible.
    if (isPlayStoreUrl(rawUrl)) {
      final id = uri.queryParameters['id']!;
      final marketUri = Uri.parse('market://details?id=$id');
      try {
        if (await canLaunchUrl(marketUri)) {
          final ok = await launchUrl(
            marketUri,
            mode: LaunchMode.externalApplication,
          );
          if (ok) return;
        }
      } on Object {
        // Fallback to HTTPS URL below.
      }
    }

    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) {
        messenger?.showSnackBar(
          SnackBar(
            content: Text(
              isMm ? 'လင့်ခ်ကို ဖွင့်၍ မရပါ။' : 'Could not open link.',
            ),
          ),
        );
      }
    } on Object {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            isMm ? 'လင့်ခ်ကို ဖွင့်၍ မရပါ။' : 'Could not open link.',
          ),
        ),
      );
    }
  }

  static Future<void> copyUrl(BuildContext context, String url, bool isMm) async {
    HapticService.light();
    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          isMm ? 'လင့်ခ်ကို ကူးယူပြီးပါပြီ။' : 'Link copied to clipboard.',
        ),
      ),
    );
  }

  @override
  State<AnnouncementBodyText> createState() => _AnnouncementBodyTextState();
}

class _AnnouncementBodyTextState extends State<AnnouncementBodyText> {
  final List<TapGestureRecognizer> _recognizers = [];

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final isMm = widget.isMyanmar;
    final colors = Theme.of(context).colorScheme;
    final baseStyle =
        widget.style ??
        Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.45);
    final urls = AnnouncementBodyText.extractHttpsUrls(widget.text);

    if (urls.isEmpty) {
      return SelectableText(widget.text, style: baseStyle);
    }

    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final match in AnnouncementBodyText._urlRegex.allMatches(widget.text)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: widget.text.substring(cursor, match.start)));
      }
      final rawMatch = match.group(0) ?? '';
      final cleanUrl = AnnouncementBodyText._trimTrailingPunctuation(rawMatch);
      final trailing = rawMatch.substring(cleanUrl.length);
      final recognizer = TapGestureRecognizer()
        ..onTap = () => AnnouncementBodyText.openUrl(context, cleanUrl, isMm);
      _recognizers.add(recognizer);
      spans.add(
        TextSpan(
          text: cleanUrl,
          recognizer: recognizer,
          style: TextStyle(
            color: colors.primary,
            fontWeight: FontWeight.w600,
            decoration: TextDecoration.underline,
            decorationColor: colors.primary,
          ),
        ),
      );
      if (trailing.isNotEmpty) {
        spans.add(TextSpan(text: trailing));
      }
      cursor = match.end;
    }
    if (cursor < widget.text.length) {
      spans.add(TextSpan(text: widget.text.substring(cursor)));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectableText.rich(TextSpan(style: baseStyle, children: spans)),
        const SizedBox(height: 10),
        for (final url in urls) ...[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                ),
                onPressed: () =>
                    AnnouncementBodyText.openUrl(context, url, isMm),
                icon: Icon(
                  AnnouncementBodyText.isPlayStoreUrl(url)
                      ? Icons.shop_rounded
                      : Icons.open_in_new_rounded,
                  size: 16,
                ),
                label: Text(
                  AnnouncementBodyText.isPlayStoreUrl(url)
                      ? (isMm ? 'Play Store ဖွင့်ရန်' : 'Open Play Store')
                      : (isMm ? 'လင့်ခ်ဖွင့်ရန်' : 'Open Link'),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                ),
                onPressed: () =>
                    AnnouncementBodyText.copyUrl(context, url, isMm),
                icon: const Icon(Icons.copy_rounded, size: 15),
                label: Text(
                  isMm ? 'Copy ကူးရန်' : 'Copy Link',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          if (url != urls.last) const SizedBox(height: 6),
        ],
      ],
    );
  }
}
