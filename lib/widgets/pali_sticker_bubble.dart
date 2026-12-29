import 'dart:io';

import 'package:flutter/material.dart';

import '../services/pali_sticker_service.dart';

/// Vibrant die-cut text accent color per sticker so every sticker feels
/// handcrafted like Viber / LINE sticker packs.
Color _stickerAccentColor(String stickerId) {
  switch (stickerId) {
    case 'sadhu':
      return const Color(0xFFB45309); // Deep saffron gold
    case 'anumodami':
      return const Color(0xFFBE185D); // Warm lotus pink
    case 'suvatthi':
      return const Color(0xFF0F766E); // Calm jade teal
    case 'sukhi':
      return const Color(0xFFC2410C); // Warm amber-terracotta
    case 'suppabhatam':
      return const Color(0xFFD97706); // Sunrise gold
    case 'subhamajjhanham':
      return const Color(0xFF15803D); // Bodhi green
    case 'subhasayanham':
      return const Color(0xFF9A3412); // Sunset bronze
    case 'subharatti':
      return const Color(0xFF3730A3); // Night indigo
    case 'namo':
      return const Color(0xFF7C2D12); // Deep robe maroon
    case 'sundaram':
      return const Color(0xFF0369A1); // Clear sky blue
    case 'atisundaram':
      return const Color(0xFFB45309); // Royal gold
    case 'bahupakaro':
      return const Color(0xFF9D174D); // Grateful rose
    case 'ama':
      return const Color(0xFF166534); // Crisp leaf green
    case 'khamatha':
      return const Color(0xFF6D28D9); // Gentle violet
    case 'puna_passama':
      return const Color(0xFF0E7490); // Horizon cyan
    case 'metta':
      return const Color(0xFFDC2626); // Loving-kindness crimson
    default:
      return const Color(0xFFB45309);
  }
}

/// Slight playful tilt angle alternating per sticker for authentic Viber vibe.
double _stickerTiltAngle(String stickerId) {
  final h = stickerId.hashCode.abs() % 5;
  switch (h) {
    case 0:
      return -0.055;
    case 1:
      return 0.04;
    case 2:
      return -0.035;
    case 3:
      return 0.05;
    default:
      return -0.025;
  }
}

/// Bold die-cut outlined sticker lettering (thick white stroke + soft shadow +
/// vibrant fill) rendered right over the bottom edge of a transparent sticker.
class ViberStickerCaption extends StatelessWidget {
  final String text;
  final String stickerId;
  final double fontSize;
  final double strokeWidth;

  const ViberStickerCaption({
    super.key,
    required this.text,
    required this.stickerId,
    this.fontSize = 16.5,
    this.strokeWidth = 5.5,
  });

  @override
  Widget build(BuildContext context) {
    final fillColor = _stickerAccentColor(stickerId);
    final angle = _stickerTiltAngle(stickerId);
    return Transform.rotate(
      angle: angle,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Soft drop shadow + thick white die-cut outline
          Text(
            text,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w900,
              height: 1.15,
              letterSpacing: 0.2,
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = strokeWidth
                ..strokeJoin = StrokeJoin.round
                ..strokeCap = StrokeCap.round
                ..color = Colors.white,
              shadows: [
                Shadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 5,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
          ),
          // Vibrant foreground fill
          Text(
            text,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w900,
              height: 1.15,
              letterSpacing: 0.2,
              color: fillColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Displays a Viber-style floating transparent die-cut Pāḷi sticker with bold
/// outlined Pāḷi lettering overlapping its lower edge (no rectangular box!).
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
    this.size = 152,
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
    final sticker = PaliStickerService.findById(widget.stickerId);
    final caption = sticker != null
        ? sticker.label(widget.isMyanmar)
        : widget.fallbackText;
    final meaning = sticker?.meaning(widget.isMyanmar);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: (meaning != null && meaning.isNotEmpty)
          ? () {
              final messenger = ScaffoldMessenger.maybeOf(context);
              messenger?.hideCurrentSnackBar();
              messenger?.showSnackBar(
                SnackBar(
                  duration: const Duration(seconds: 2),
                  behavior: SnackBarBehavior.floating,
                  content: Text('$caption — $meaning'),
                ),
              );
            }
          : null,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: SizedBox(
          width: widget.size + 14,
          child: Stack(
            alignment: Alignment.bottomCenter,
            clipBehavior: Clip.none,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: SizedBox(
                  height: widget.size,
                  width: widget.size,
                  child: _cachedFile != null
                      ? Image.file(
                          _cachedFile!,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.medium,
                          errorBuilder: (_, _, _) =>
                              _fallbackEmoji(sticker),
                        )
                      : _fallbackEmoji(sticker, showSpinner: _loading),
                ),
              ),
              Positioned(
                left: -6,
                right: -6,
                bottom: 0,
                child: ViberStickerCaption(
                  text: caption,
                  stickerId: widget.stickerId,
                  fontSize: widget.isMyanmar ? 15.5 : 16.5,
                  strokeWidth: 5.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fallbackEmoji(PaliSticker? sticker, {bool showSpinner = false}) {
    return Center(
      child: showSpinner
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(
              sticker?.emojiFallback ?? '🙏',
              style: const TextStyle(fontSize: 64),
            ),
    );
  }
}
