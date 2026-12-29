import 'dart:io';

import 'package:flutter/material.dart';

import '../services/haptic_service.dart';
import '../services/pali_sticker_service.dart';
import 'pali_sticker_bubble.dart';

/// Downloadable Viber-style transparent Pāḷi Sticker Picker sheet with 1-tap
/// full pack download and instant tap-to-send grid.
class PaliStickerPickerSheet extends StatefulWidget {
  final bool isMyanmar;
  final ValueChanged<PaliSticker> onSelectSticker;

  const PaliStickerPickerSheet({
    super.key,
    required this.isMyanmar,
    required this.onSelectSticker,
  });

  static Future<void> show(
    BuildContext context, {
    required bool isMyanmar,
    required ValueChanged<PaliSticker> onSelectSticker,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => PaliStickerPickerSheet(
        isMyanmar: isMyanmar,
        onSelectSticker: onSelectSticker,
      ),
    );
  }

  @override
  State<PaliStickerPickerSheet> createState() => _PaliStickerPickerSheetState();
}

class _PaliStickerPickerSheetState extends State<PaliStickerPickerSheet> {
  final Map<String, File> _cached = {};
  List<PaliSticker> _recent = const [];
  int _cachedCount = 0;

  @override
  void initState() {
    super.initState();
    PaliStickerService.cacheRevision.addListener(_refreshCacheState);
    _init();
  }

  @override
  void dispose() {
    PaliStickerService.cacheRevision.removeListener(_refreshCacheState);
    super.dispose();
  }

  Future<void> _init() async {
    await _refreshCacheState();
    await PaliStickerService.refreshManifest();
    await _refreshCacheState();
  }

  Future<void> _refreshCacheState() async {
    final list = PaliStickerService.stickersNotifier.value;
    final found = <String, File>{};
    for (final s in list) {
      final f = await PaliStickerService.getCachedFile(s);
      if (f != null) found[s.id] = f;
    }
    final recent = await PaliStickerService.getRecentStickers();
    if (!mounted) return;
    setState(() {
      _cached
        ..clear()
        ..addAll(found);
      _recent = recent;
      _cachedCount = found.length;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.62,
        child: ValueListenableBuilder<List<PaliSticker>>(
          valueListenable: PaliStickerService.stickersNotifier,
          builder: (context, stickers, _) {
            final allDownloaded =
                stickers.isNotEmpty && _cachedCount >= stickers.length;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 16, 8),
                  child: Row(
                    children: [
                      Icon(Icons.mood_rounded, color: colors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isMm
                              ? 'ပါဠိစတစ်ကာများ (${stickers.length})'
                              : 'Pāḷi Stickers (${stickers.length})',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      ValueListenableBuilder<bool>(
                        valueListenable: PaliStickerService.isDownloadingPack,
                        builder: (context, downloading, _) {
                          if (downloading) {
                            return const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            );
                          }
                          if (allDownloaded) {
                            return Chip(
                              visualDensity: VisualDensity.compact,
                              avatar: Icon(
                                Icons.check_circle_rounded,
                                size: 16,
                                color: Colors.green.shade700,
                              ),
                              label: Text(
                                isMm ? 'အသင့်ရှိပြီး' : 'Offline ready',
                                style: const TextStyle(fontSize: 11),
                              ),
                            );
                          }
                          return FilledButton.tonalIcon(
                            onPressed: () async {
                              await PaliStickerService.downloadAllStickers();
                              await _refreshCacheState();
                            },
                            icon: const Icon(Icons.download_rounded, size: 16),
                            label: Text(
                              isMm
                                  ? 'ဒေါင်းရန် ($_cachedCount/${stickers.length})'
                                  : 'Download ($_cachedCount/${stickers.length})',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: PaliStickerService.isDownloadingPack,
                  builder: (context, downloading, _) {
                    if (!downloading) return const SizedBox.shrink();
                    return ValueListenableBuilder<double>(
                      valueListenable: PaliStickerService.downloadProgress,
                      builder: (context, progress, _) => Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                        child: LinearProgressIndicator(value: progress),
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                if (_recent.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        isMm ? 'မကြာသေးမီက သုံးထားသော' : 'Recent',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 68,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      itemCount: _recent.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, idx) {
                        final r = _recent[idx];
                        final rFile = _cached[r.id];
                        return InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            HapticService.light();
                            Navigator.pop(context);
                            widget.onSelectSticker(r);
                          },
                          child: SizedBox(
                            width: 58,
                            child: rFile != null
                                ? Image.file(rFile, fit: BoxFit.contain)
                                : Center(
                                    child: Text(
                                      r.emojiFallback,
                                      style: const TextStyle(fontSize: 30),
                                    ),
                                  ),
                          ),
                        );
                      },
                    ),
                  ),
                  const Divider(height: 1),
                ],
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 18),
                    itemCount: stickers.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 14,
                          crossAxisSpacing: 8,
                          childAspectRatio: 0.92,
                        ),
                    itemBuilder: (context, index) {
                      final s = stickers[index];
                      final file = _cached[s.id];
                      return InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () {
                          HapticService.light();
                          Navigator.pop(context);
                          widget.onSelectSticker(s);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 2,
                            vertical: 4,
                          ),
                          child: Stack(
                            alignment: Alignment.bottomCenter,
                            clipBehavior: Clip.none,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: file != null
                                    ? Image.file(
                                        file,
                                        fit: BoxFit.contain,
                                        filterQuality: FilterQuality.medium,
                                        errorBuilder: (_, _, _) => Center(
                                          child: Text(
                                            s.emojiFallback,
                                            style: const TextStyle(
                                              fontSize: 40,
                                            ),
                                          ),
                                        ),
                                      )
                                    : Center(
                                        child: Text(
                                          s.emojiFallback,
                                          style: const TextStyle(fontSize: 40),
                                        ),
                                      ),
                              ),
                              Positioned(
                                left: -2,
                                right: -2,
                                bottom: 0,
                                child: ViberStickerCaption(
                                  text: s.label(isMm),
                                  stickerId: s.id,
                                  fontSize: isMm ? 10.2 : 11,
                                  strokeWidth: 3.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
