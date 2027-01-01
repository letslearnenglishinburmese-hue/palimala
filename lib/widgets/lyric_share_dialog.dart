import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/pali_song_models.dart';

/// Displays a shareable Quote Card for a Pāḷi song lyric line and lets the user
/// share it as a high-res PNG image or copy it as formatted text.
class LyricShareDialog extends StatefulWidget {
  final PaliSong song;
  final PaliSongLyricLine line;
  final bool isMyanmar;

  const LyricShareDialog({
    super.key,
    required this.song,
    required this.line,
    required this.isMyanmar,
  });

  String get shareText {
    final buffer = StringBuffer();
    buffer.writeln('🎵 ${isMyanmar ? song.titleMm : song.titleRoman}');
    buffer.writeln();
    buffer.writeln('“${line.paliMm}”');
    buffer.writeln(line.paliRoman);
    buffer.writeln();
    buffer.writeln(line.meaningMm);
    buffer.writeln(line.meaningEn);
    buffer.writeln();
    buffer.write(
      isMyanmar
          ? '— Pali Bank အက်ပ်ဖြင့် ပါဠိဂီတနားထောင် လေ့ကျင့်ပါ'
          : '— Learn Spoken Pāḷi with Songs on Pali Bank',
    );
    return buffer.toString();
  }

  @override
  State<LyricShareDialog> createState() => _LyricShareDialogState();
}

class _LyricShareDialogState extends State<LyricShareDialog> {
  final GlobalKey _cardBoundaryKey = GlobalKey();
  bool _isSharingImage = false;

  Future<void> _shareAsImage() async {
    if (_isSharingImage) return;
    if (kIsWeb) {
      await _shareAsText();
      return;
    }
    setState(() => _isSharingImage = true);
    try {
      final boundary =
          _cardBoundaryKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) {
        throw StateError('Quote card is not ready');
      }
      final image = await boundary.toImage(pixelRatio: 3.0);
      final ByteData? byteData;
      try {
        byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      } finally {
        image.dispose();
      }
      if (byteData == null) {
        throw StateError('Failed to encode PNG');
      }
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/pali_bank_lyric_${widget.song.id}.png');
      await file.writeAsBytes(byteData.buffer.asUint8List());
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: widget.shareText,
        ),
      );
    } on Object {
      await _shareAsText();
    } finally {
      if (mounted) {
        setState(() => _isSharingImage = false);
      }
    }
  }

  Future<void> _shareAsText() async {
    try {
      await SharePlus.instance.share(ShareParams(text: widget.shareText));
    } on Object {
      await _copyText();
    }
  }

  Future<void> _copyText() async {
    await Clipboard.setData(ClipboardData(text: widget.shareText));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.isMyanmar
              ? 'သီချင်းစာသားကို ကူးယူပြီးပါပြီ'
              : 'Lyric copied to clipboard',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isMm = widget.isMyanmar;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.share_rounded, color: colors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isMm ? 'သီချင်းစာသားကတ် မျှဝေရန်' : 'Share Lyric Card',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 10),
            RepaintBoundary(
              key: _cardBoundaryKey,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFF0F3D3E),
                      Color(0xFF1A5E63),
                      Color(0xFF143642),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.music_note_rounded,
                                color: Colors.amberAccent,
                                size: 14,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                widget.song.titleRoman,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      '“${widget.line.paliMm}”',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.line.paliRoman,
                      style: TextStyle(
                        color: Colors.amberAccent.shade100,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      height: 1,
                      width: 48,
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      widget.line.meaningMm,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.94),
                        fontSize: 14,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.line.meaningEn,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontSize: 12.5,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Pali Bank · Pāḷi Songs',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                        Text(
                          widget.song.genre,
                          style: TextStyle(
                            color: Colors.amberAccent.withValues(alpha: 0.85),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _isSharingImage ? null : _shareAsImage,
                    icon: _isSharingImage
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.image_outlined),
                    label: Text(isMm ? 'ပုံကတ် မျှဝေမည်' : 'Share Card'),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: _copyText,
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: Text(isMm ? 'ကူးယူ' : 'Copy'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
