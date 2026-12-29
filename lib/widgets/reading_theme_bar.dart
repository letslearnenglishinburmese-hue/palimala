import 'package:flutter/material.dart';

import '../app_data.dart';
import '../services/chat_local_store.dart';
import '../services/haptic_service.dart';

/// Kindle / SuttaCentral-inspired reading paper & font-size control bar for
/// comfortable long-form Pāḷi study.
class ReadingThemeBar extends StatelessWidget {
  final bool isMyanmar;

  const ReadingThemeBar({super.key, required this.isMyanmar});

  static Color? resolvePaperColor(String paper, bool isDark) {
    return switch (paper) {
      'sepia' => isDark ? const Color(0xFF231D15) : const Color(0xFFF6EFE0),
      'night' => const Color(0xFF141312),
      _ => null,
    };
  }

  static Color? resolveTextColor(String paper, bool isDark) {
    return switch (paper) {
      'sepia' => isDark ? const Color(0xFFEDE2CE) : const Color(0xFF3A2D1E),
      'night' => const Color(0xFFE7E2DC),
      _ => null,
    };
  }

  static Future<void> showSheet(
    BuildContext context, {
    required bool isMyanmar,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: ReadingThemeBar(isMyanmar: isMyanmar),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMm = isMyanmar;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return ValueListenableBuilder<String>(
      valueListenable: ChatLocalStore.readingPaperNotifier,
      builder: (context, paper, _) {
        return ValueListenableBuilder<double>(
          valueListenable: ChatLocalStore.readingFontScaleNotifier,
          builder: (context, scale, _) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMm
                      ? 'စာဖတ်စာရွက် အရောင်နှင့် စာလုံးအရွယ်'
                      : 'Reading Paper & Font Size',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (final opt in [
                      ('default', isMm ? 'ပုံမှန်' : 'Default', colors.surface),
                      ('sepia', isMm ? 'Sepia (ဝါ)' : 'Sepia', const Color(0xFFF6EFE0)),
                      ('night', isMm ? 'ညမုဒ်' : 'Night', const Color(0xFF1A1816)),
                    ]) ...[
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            HapticService.selection();
                            ChatLocalStore.setReadingPaper(opt.$1);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: opt.$3,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: paper == opt.$1
                                    ? colors.primary
                                    : colors.outlineVariant,
                                width: paper == opt.$1 ? 2 : 1,
                              ),
                            ),
                            child: Text(
                              opt.$2,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: opt.$1 == 'night'
                                    ? Colors.white
                                    : (opt.$1 == 'sepia'
                                          ? const Color(0xFF3A2D1E)
                                          : colors.onSurface),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (opt.$1 != 'night') const SizedBox(width: 8),
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Text('A', style: TextStyle(fontSize: 13)),
                    Expanded(
                      child: Slider(
                        value: scale,
                        min: 0.85,
                        max: 1.45,
                        divisions: 6,
                        label: '${(scale * 100).round()}%',
                        onChanged: (v) {
                          ChatLocalStore.setReadingFontScale(v);
                        },
                      ),
                    ),
                    const Text(
                      'A',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// Utility helper to look up a [VocabItem] across all loaded categories by
/// its normalized `paliRoman` key.
VocabItem? findVocabByNormalizedKey(
  String normalizedKey,
  List<MainCategory> categories,
) {
  final target = normalizedKey.trim().toLowerCase();
  if (target.isEmpty) return null;
  for (final cat in categories) {
    for (final sub in cat.subCategories) {
      final list = sub.vocabList ?? const <VocabItem>[];
      for (final w in list) {
        if (w.paliRoman.trim().toLowerCase() == target) {
          return w;
        }
      }
    }
  }
  return null;
}
