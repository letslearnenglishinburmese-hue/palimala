import 'package:flutter/material.dart';

/// Collapsible Roman Pāḷi diacritic quick-insert bar (`ā ī ū ṃ ṅ ñ ṭ ḍ ṇ ḷ`).
///
/// Sits compactly at the top-right corner of a text input box by default.
/// Tapping the toggle pill expands all 10 diacritics horizontally to the left
/// and keeps them visible until tapped again to collapse.
class PaliDiacriticBar extends StatefulWidget {
  final TextEditingController controller;
  final bool isMyanmar;
  final ValueChanged<String>? onTextChanged;
  final bool initiallyExpanded;
  final bool showToggleButton;

  const PaliDiacriticBar({
    super.key,
    required this.controller,
    required this.isMyanmar,
    this.onTextChanged,
    this.initiallyExpanded = false,
    this.showToggleButton = true,
  });

  static const List<String> diacritics = [
    'ā',
    'ī',
    'ū',
    'ṃ',
    'ṅ',
    'ñ',
    'ṭ',
    'ḍ',
    'ṇ',
    'ḷ',
  ];

  static const List<String> uppercaseDiacritics = [
    'Ā',
    'Ī',
    'Ū',
    'Ṃ',
    'Ṅ',
    'Ñ',
    'Ṭ',
    'Ḍ',
    'Ṇ',
    'Ḷ',
  ];

  @override
  State<PaliDiacriticBar> createState() => _PaliDiacriticBarState();
}

class _PaliDiacriticBarState extends State<PaliDiacriticBar> {
  late bool _expanded = widget.initiallyExpanded;
  bool _uppercase = false;

  void _insertChar(String ch) {
    final ctrl = widget.controller;
    final text = ctrl.text;
    final sel = ctrl.selection;
    final start = sel.isValid && sel.start >= 0 ? sel.start : text.length;
    final end = sel.isValid && sel.end >= 0 ? sel.end : text.length;
    final updated = text.replaceRange(start, end, ch);
    ctrl.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + ch.length),
    );
    widget.onTextChanged?.call(updated);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.centerRight,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        alignment: Alignment.centerRight,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_expanded)
              Flexible(
                child: Container(
                  margin: const EdgeInsets.only(right: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: colors.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    reverse: true,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Tooltip(
                            message: widget.isMyanmar
                                ? (_uppercase
                                      ? 'စာလုံးအသေး ပြောင်းရန်'
                                      : 'စာလုံးအကြီး ပြောင်းရန်')
                                : (_uppercase ? 'Lowercase' : 'Uppercase'),
                            child: InkWell(
                              key: const Key('pali_diacritic_case_btn'),
                              borderRadius: BorderRadius.circular(8),
                              onTap: () =>
                                  setState(() => _uppercase = !_uppercase),
                              child: Container(
                                constraints: const BoxConstraints(
                                  minWidth: 34,
                                  minHeight: 34,
                                ),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: _uppercase
                                      ? colors.primary
                                      : colors.secondaryContainer.withValues(
                                          alpha: 0.85,
                                        ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  _uppercase ? 'AA' : 'Aa',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                    color: _uppercase
                                        ? colors.onPrimary
                                        : colors.onSecondaryContainer,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        for (final ch in (_uppercase
                            ? PaliDiacriticBar.uppercaseDiacritics
                            : PaliDiacriticBar.diacritics))
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => _insertChar(ch),
                              child: Container(
                                constraints: const BoxConstraints(
                                  minWidth: 34,
                                  minHeight: 34,
                                ),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: colors.surface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: colors.outlineVariant.withValues(
                                      alpha: 0.5,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  ch,
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                    color: colors.onSurface,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            if (widget.showToggleButton)
              Tooltip(
                message: _expanded
                    ? (widget.isMyanmar
                          ? 'ရိုမာန်ပါဠိ အက္ခရာဘား ပိတ်ရန်'
                          : 'Hide Pāḷi diacritics')
                    : (widget.isMyanmar
                          ? 'ရိုမာန်ပါဠိ အက္ခရာများ (ā ī ū ṃ...)'
                          : 'Show Pāḷi diacritics (ā ī ū ṃ...)'),
                child: InkWell(
                  key: const Key('pali_diacritic_toggle_btn'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => _expanded = !_expanded),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _expanded
                          ? colors.primary
                          : colors.primaryContainer.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: colors.primary.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'ā',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                            color: _expanded
                                ? colors.onPrimary
                                : colors.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          _expanded
                              ? Icons.close_rounded
                              : Icons.chevron_left_rounded,
                          size: 14,
                          color: _expanded
                              ? colors.onPrimary
                              : colors.onPrimaryContainer,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
