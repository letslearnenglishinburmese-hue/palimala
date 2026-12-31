import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../app_data.dart';
import '../pali_transliteration.dart';
import '../services/tts_service.dart';

/// Displays a Pāḷi sentence where every word can be tapped to look up its
/// meaning across the bundled/downloaded vocabulary bank.
class TapToLookupPaliText extends StatefulWidget {
  final String text;
  final TextStyle? style;
  final bool isMyanmar;
  final Set<String> savedWords;
  final ValueChanged<VocabItem> onSavedWordToggle;

  const TapToLookupPaliText({
    super.key,
    required this.text,
    required this.isMyanmar,
    required this.savedWords,
    required this.onSavedWordToggle,
    this.style,
  });

  /// Opens a bottom sheet showing every word in [sentence] as tappable chips
  /// with instant dictionary lookup, TTS playback, and bookmark toggle.
  static void showSentenceLookupSheet(
    BuildContext context, {
    required String sentence,
    required bool isMyanmar,
    required Set<String> savedWords,
    required ValueChanged<VocabItem> onSavedWordToggle,
  }) {
    final words = sentence
        .split(RegExp(r'\s+'))
        .map((w) => w.replaceAll(RegExp(r'[။၊.,?!“”"()\[\]—–-]'), '').trim())
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return;

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        var selectedWord = words.first;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final matches = lookupPaliWord(selectedWord, isMyanmar: isMyanmar);
            final colors = Theme.of(ctx).colorScheme;
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isMyanmar
                          ? 'စကားလုံးကို နှိပ်၍ အဓိပ္ပာယ်ကြည့်ပါ'
                          : 'Tap a word to look up its meaning',
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final word in words)
                          ChoiceChip(
                            label: Text(word),
                            selected: selectedWord == word,
                            onSelected: (_) =>
                                setSheetState(() => selectedWord = word),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (matches.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          isMyanmar
                              ? '“$selectedWord” အတွက် ဝေါဟာရဘဏ်တွင် တိုက်ရိုက်မတွေ့သေးပါ။'
                              : 'No direct match found for “$selectedWord”.',
                          style: TextStyle(color: colors.onSurfaceVariant),
                        ),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 260),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: matches.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (_, idx) {
                            final item = matches[idx];
                            final isSaved = savedWords.contains(item.paliRoman);
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                isMyanmar ? item.paliMm : item.paliRoman,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                isMyanmar ? item.translateMm : item.translateEn,
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: isMyanmar
                                        ? 'အသံနားထောင်ရန်'
                                        : 'Listen',
                                    icon: const Icon(Icons.volume_up_rounded),
                                    onPressed: () =>
                                        TtsService.speakPali(item.paliRoman),
                                  ),
                                  IconButton(
                                    tooltip: isMyanmar ? 'သိမ်းရန်' : 'Save',
                                    icon: Icon(
                                      isSaved
                                          ? Icons.bookmark_rounded
                                          : Icons.bookmark_border_rounded,
                                    ),
                                    onPressed: () {
                                      onSavedWordToggle(item);
                                      Navigator.pop(sheetContext);
                                    },
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Looks up [token] across all loaded vocabulary items with stem matching.
  static List<VocabItem> lookupPaliWord(
    String token, {
    required bool isMyanmar,
  }) {
    final cleaned = token
        .replaceAll(RegExp(r'[။၊.,?!“”"()\[\]—–-]'), '')
        .trim();
    if (cleaned.isEmpty) return const [];
    final query = normalizePaliSearch(cleaned);
    if (query.isEmpty) return const [];

    final stems = <String>{query};
    if (isMyanmar) {
      for (final suffix in [
        'သ္မိံ',
        'မှာ',
        'ဿ',
        'ေန',
        'ေဟိ',
        'ေသု',
        'န္တိ',
        'တိ',
        'တွာ',
        'ော',
        'ံ',
        'ေ',
        'ာ',
      ]) {
        if (query.endsWith(suffix) && query.length > suffix.length + 1) {
          stems.add(query.substring(0, query.length - suffix.length));
        }
      }
    } else {
      for (final suffix in [
        'smim',
        'mha',
        'assa',
        'ena',
        'ehi',
        'esu',
        'nti',
        'tva',
        'ti',
        'o',
        'm',
        'e',
        'a',
      ]) {
        if (query.endsWith(suffix) && query.length > suffix.length + 2) {
          stems.add(query.substring(0, query.length - suffix.length));
        }
      }
    }

    final exact = <VocabItem>[];
    final partial = <VocabItem>[];
    final seen = <String>{};

    for (final category in AppDataRepository.categories) {
      if (category.id == 'pali_stories' ||
          category.id == 'dialogues' ||
          category.id == 'pali_proverbs' ||
          category.id == 'pali_gatha_composition') {
        continue;
      }
      for (final sub in category.subCategories) {
        for (final item in sub.vocabList ?? const <VocabItem>[]) {
          final targetRaw = isMyanmar ? item.paliMm : item.paliRoman;
          final target = normalizePaliSearch(
            targetRaw.replaceAll(RegExp(r'\([^)]*\)'), ''),
          );
          if (target.isEmpty) continue;
          final parts = target.split('/').map((s) => s.trim()).toList();
          if (parts.any((p) => p == query || stems.contains(p))) {
            if (seen.add(item.paliRoman)) exact.add(item);
          } else if (stems.any(
            (stem) =>
                stem.length >= 3 &&
                parts.any((p) => p.startsWith(stem) || stem.startsWith(p)),
          )) {
            if (seen.add(item.paliRoman)) partial.add(item);
          }
        }
      }
    }
    return [...exact, ...partial].take(6).toList();
  }

  @override
  State<TapToLookupPaliText> createState() => _TapToLookupPaliTextState();
}

class _TapToLookupPaliTextState extends State<TapToLookupPaliText> {
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    super.dispose();
  }

  void _clearRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  String _cleanToken(String raw) {
    return raw
        .replaceAll(RegExp(r'[။၊.,?!“”"()\[\]—–-]'), '')
        .trim();
  }

  List<VocabItem> _lookupWord(String token) {
    final cleaned = _cleanToken(token);
    if (cleaned.isEmpty) return const [];
    final query = normalizePaliSearch(cleaned);
    if (query.isEmpty) return const [];

    // Also build a stem candidate by stripping common Pāḷi endings.
    final stems = <String>{query};
    if (widget.isMyanmar) {
      for (final suffix in ['သ္မိံ', 'မှာ', 'ဿ', 'ေန', 'ေဟိ', 'ေသု', 'န္တိ', 'တိ', 'တွာ', 'ော', 'ံ', 'ေ', 'ာ']) {
        if (query.endsWith(suffix) && query.length > suffix.length + 1) {
          stems.add(query.substring(0, query.length - suffix.length));
        }
      }
    } else {
      for (final suffix in ['smim', 'mha', 'assa', 'ena', 'ehi', 'esu', 'nti', 'tva', 'ti', 'o', 'm', 'e', 'a']) {
        if (query.endsWith(suffix) && query.length > suffix.length + 2) {
          stems.add(query.substring(0, query.length - suffix.length));
        }
      }
    }

    final exact = <VocabItem>[];
    final partial = <VocabItem>[];
    final seen = <String>{};

    for (final category in AppDataRepository.categories) {
      if (category.id == 'pali_stories' ||
          category.id == 'dialogues' ||
          category.id == 'pali_proverbs' ||
          category.id == 'pali_gatha_composition') {
        continue;
      }
      for (final sub in category.subCategories) {
        for (final item in sub.vocabList ?? const <VocabItem>[]) {
          final targetRaw = widget.isMyanmar ? item.paliMm : item.paliRoman;
          final target = normalizePaliSearch(
            targetRaw.replaceAll(RegExp(r'\([^)]*\)'), ''),
          );
          if (target.isEmpty) continue;
          final parts = target.split('/').map((s) => s.trim()).toList();
          if (parts.any((p) => p == query || stems.contains(p))) {
            if (seen.add(item.paliRoman)) exact.add(item);
          } else if (stems.any(
            (stem) =>
                stem.length >= 3 &&
                parts.any((p) => p.startsWith(stem) || stem.startsWith(p)),
          )) {
            if (seen.add(item.paliRoman)) partial.add(item);
          }
        }
      }
    }
    return [...exact, ...partial].take(6).toList();
  }

  void _showLookupSheet(String rawWord) {
    final cleaned = _cleanToken(rawWord);
    if (cleaned.isEmpty) return;
    final matches = _lookupWord(cleaned);
    final isMm = widget.isMyanmar;

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final colors = Theme.of(sheetContext).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.menu_book_rounded, color: colors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        cleaned,
                        style: Theme.of(sheetContext).textTheme.titleLarge
                            ?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colors.primary,
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (matches.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      isMm
                          ? 'ဤစကားလုံးအတွက် ဝေါဟာရဘဏ်တွင် တိုက်ရိုက်မတွေ့သေးပါ။'
                          : 'No direct match found in the vocabulary bank.',
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: matches.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, idx) {
                        final item = matches[idx];
                        final isSaved = widget.savedWords.contains(
                          item.paliRoman,
                        );
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            isMm ? item.paliMm : item.paliRoman,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            isMm ? item.translateMm : item.translateEn,
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: isMm ? 'အသံနားထောင်ရန်' : 'Listen',
                                icon: const Icon(Icons.volume_up_rounded),
                                onPressed: () =>
                                    TtsService.speakPali(item.paliRoman),
                              ),
                              IconButton(
                                tooltip: isMm ? 'သိမ်းရန်' : 'Save',
                                icon: Icon(
                                  isSaved
                                      ? Icons.bookmark_rounded
                                      : Icons.bookmark_border_rounded,
                                ),
                                onPressed: () {
                                  widget.onSavedWordToggle(item);
                                  Navigator.pop(sheetContext);
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    _clearRecognizers();
    final tokens = widget.text.split(RegExp(r'(\s+)'));
    final spans = <InlineSpan>[];

    for (final token in tokens) {
      if (token.trim().isEmpty) {
        spans.add(TextSpan(text: token));
        continue;
      }
      final recognizer = TapGestureRecognizer()
        ..onTap = () => _showLookupSheet(token);
      _recognizers.add(recognizer);
      spans.add(TextSpan(text: token, recognizer: recognizer));
    }

    return Text.rich(TextSpan(style: widget.style, children: spans));
  }
}
