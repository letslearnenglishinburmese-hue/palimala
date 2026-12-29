import 'dart:io';

import 'package:flutter/material.dart';

import '../services/pali_sticker_service.dart';

/// Displays a Pāḷi sticker inside a chat message bubble.
/// Loads instantaneously from the local cache when available, otherwise fetches
/// the tiny WebP sticker once from GitHub and caches it for offline reuse.
class PaliStickerBubble extends StatefulWidget {
  final String stickerId;
  final String fallbackText;
  final bool isMyanmar;
  final double size;

  const PaliStickerBubble({
    super.key,
    required this.stickerId,
    required this.fallbackText,
    required this.isMyanmar,
    this.size = 128,
  });

  @override
  State<PaliStickerBubble> createState() => _PaliStickerBubbleState();
}

class _PaliStickerBubbleState extends State<PaliStickerBubble> {
  File? _cachedFile;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadSticker();
    PaliStickerService.cacheRevision.addListener(_onCacheUpdated);
  }

  @override
  void didUpdateWidget(covariant PaliStickerBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stickerId != widget.stickerId) {
      _cachedFile = null;
      _loadSticker();
    }
  }

  @override
  void dispose() {
    PaliStickerService.cacheRevision.removeListener(_onCacheUpdated);
    super.dispose();
  }

  void _onCacheUpdated() {
    if (!mounted || _cachedFile != null) return;
    _loadSticker();
  }

  Future<void> _loadSticker() async {
    final sticker = PaliStickerService.findById(widget.stickerId);
    if (sticker == null) return;
    final local = await PaliStickerService.getCachedFile(sticker);
    if (!mounted) return;
    if (local != null) {
      setState(() => _cachedFile = local);
      return;
    }
    if (_loading) return;
    setState(() => _loading = true);
    final fetched = await PaliStickerService.ensureStickerFile(sticker);
    if (!mounted) return;
    setState(() {
      _cachedFile = fetched;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sticker = PaliStickerService.findById(widget.stickerId);
    final caption = sticker != null
        ? sticker.label(widget.isMyanmar)
        : widget.fallbackText;
    final meaning = sticker?.meaning(widget.isMyanmar);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: _cachedFile != null
                ? Image.file(
                    _cachedFile!,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => _fallbackCard(colors, sticker),
                  )
                : _fallbackCard(colors, sticker, showSpinner: _loading),
          ),
        ),
        const SizedBox(height: 5),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: colors.primaryContainer.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            caption,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: colors.onPrimaryContainer,
            ),
          ),
        ),
        if (meaning != null && meaning.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            meaning,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 10.5,
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }

  Widget _fallbackCard(
    ColorScheme colors,
    PaliSticker? sticker, {
    bool showSpinner = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Center(
        child: showSpinner
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(
                sticker?.emojiFallback ?? '🙏',
                style: const TextStyle(fontSize: 44),
              ),
      ),
    );
  }
}
