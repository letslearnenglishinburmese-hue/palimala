import 'package:flutter/material.dart';

import '../pali_name_helper.dart';

/// Reusable bottom sheet offering curated male & female Pāḷi name suggestions
/// with bilingual meanings, search, and a 1-tap random picker.
class PaliNamePickerSheet extends StatefulWidget {
  final bool isMyanmar;
  final String initialGender; // 'male' | 'female' | 'all'

  const PaliNamePickerSheet({
    super.key,
    required this.isMyanmar,
    this.initialGender = 'all',
  });

  static Future<String?> show(
    BuildContext context, {
    required bool isMyanmar,
    String? userRole,
  }) async {
    final initialGender = switch (userRole) {
      'bhikkhu' || 'samanera' || 'lay_male' => 'male',
      'silashin' || 'lay_female' => 'female',
      _ => 'all',
    };
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => PaliNamePickerSheet(
        isMyanmar: isMyanmar,
        initialGender: initialGender,
      ),
    );
  }

  @override
  State<PaliNamePickerSheet> createState() => _PaliNamePickerSheetState();
}

class _PaliNamePickerSheetState extends State<PaliNamePickerSheet> {
  late String _gender;
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _gender = widget.initialGender;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _t(String mm, String en) => widget.isMyanmar ? mm : en;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final query = _searchCtrl.text.trim().toLowerCase();
    final source = switch (_gender) {
      'male' => PaliNameHelper.maleNames,
      'female' => PaliNameHelper.femaleNames,
      _ => PaliNameHelper.allSuggestions,
    };
    final items = query.isEmpty
        ? source
        : source
              .where(
                (n) =>
                    n.roman.toLowerCase().contains(query) ||
                    n.myanmar.contains(query) ||
                    n.meaningMm.contains(query) ||
                    n.meaningEn.toLowerCase().contains(query),
              )
              .toList();

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 2, 12, 8),
                child: Row(
                  children: [
                    Icon(Icons.auto_awesome_rounded, color: cs.primary, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _t('ပါဠိနာမည် ရွေးချယ်ရန်', 'Choose a Pāḷi Name'),
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.refresh_rounded, size: 17),
                      label: Text(_t('ကျပန်းရွေးမည်', 'Random')),
                      onPressed: () {
                        final pick = PaliNameHelper.pickRandom(gender: _gender);
                        Navigator.pop(
                          context,
                          widget.isMyanmar ? pick.myanmar : pick.roman,
                        );
                      },
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                      value: 'male',
                      label: Text(_t('အမျိုးသား', 'Male')),
                    ),
                    ButtonSegment(
                      value: 'female',
                      label: Text(_t('အမျိုးသမီး', 'Female')),
                    ),
                    ButtonSegment(
                      value: 'all',
                      label: Text(_t('အားလုံး', 'All')),
                    ),
                  ],
                  selected: {_gender},
                  onSelectionChanged: (sel) =>
                      setState(() => _gender = sel.first),
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: _t(
                      'နာမည် သို့မဟုတ် အဓိပ္ပာယ် ရှာရန်...',
                      'Search name or meaning...',
                    ),
                    isDense: true,
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Text(
                          _t('ရှာဖွေမှုနှင့် ကိုက်ညီသော နာမည် မရှိပါ။', 'No matching names found.'),
                          style: TextStyle(color: cs.onSurfaceVariant),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (_, i) {
                          final item = items[i];
                          final primary = widget.isMyanmar
                              ? item.myanmar
                              : item.roman;
                          final secondary = widget.isMyanmar
                              ? item.roman
                              : item.myanmar;
                          return InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => Navigator.pop(context, primary),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: cs.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: cs.outlineVariant.withValues(
                                    alpha: 0.45,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              primary,
                                              style: const TextStyle(
                                                fontSize: 15.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              secondary,
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: cs.primary,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          widget.isMyanmar
                                              ? item.meaningMm
                                              : item.meaningEn,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: cs.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.check_circle_outline_rounded,
                                    color: cs.primary.withValues(alpha: 0.7),
                                    size: 20,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
