import 'dart:io';

import 'package:flutter/material.dart';

import '../services/pali_sticker_service.dart';

/// Downloadable Pāḷi Sticker Picker sheet with 1-tap full pack download
/// and instant tap-to-send grid.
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
    if (!mounted) return;
    setState(() {
      _cached
        ..clear()
        ..addAll(found);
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
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.all(14),
                    itemCount: stickers.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 4,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 0.78,
                        ),
                    itemBuilder: (context, index) {
                      final s = stickers[index];
                      final file = _cached[s.id];
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          Navigator.pop(context);
                          widget.onSelectSticker(s);
                        },
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: colors.outlineVariant.withValues(
                                alpha: 0.35,
                              ),
                            ),
                          ),
                          child: Column(
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: file != null
                                      ? Image.file(
                                          file,
                                          fit: BoxFit.contain,
                                          errorBuilder: (_, _, _) => Center(
                                            child: Text(
                                              s.emojiFallback,
                                              style: const TextStyle(
                                                fontSize: 28,
                                              ),
                                            ),
                                          ),
                                        )
                                      : Center(
                                          child: Text(
                                            s.emojiFallback,
                                            style: const TextStyle(
                                              fontSize: 28,
                                            ),
                                          ),
                                        ),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                s.label(isMm),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 9.8,
                                  fontWeight: FontWeight.w700,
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
