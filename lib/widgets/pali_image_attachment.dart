import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Displays an attached HTTPS photo inside a Chat bubble or Pāḷi Post card
/// with smooth loading state and tap-to-zoom full-screen viewer + Save/Share.
class PaliImageAttachment extends StatelessWidget {
  final String imageUrl;
  final double maxHeight;
  final double borderRadius;

  const PaliImageAttachment({
    super.key,
    required this.imageUrl,
    this.maxHeight = 240,
    this.borderRadius = 14,
  });

  Future<void> _saveOrShareImage(BuildContext context) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final uri = Uri.parse(imageUrl);
      if (uri.scheme != 'https') return;
      final res = await http.get(uri).timeout(const Duration(seconds: 20));
      if (res.statusCode != 200 || res.bodyBytes.isEmpty) {
        throw Exception('HTTP ${res.statusCode}');
      }
      final bytes = Uint8List.fromList(res.bodyBytes);
      final dir = await getTemporaryDirectory();
      final ext = imageUrl.toLowerCase().contains('.png') ? 'png' : 'jpg';
      final file = File(
        '${dir.path}/pali_bank_${DateTime.now().millisecondsSinceEpoch}.$ext',
      );
      await file.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: 'Pali Bank',
        ),
      );
    } on Object catch (_) {
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('Could not save/share image. Please check connection.'),
        ),
      );
    }
  }

  void _openFullScreen(BuildContext context) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialogCtx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.broken_image_outlined,
                    color: Colors.white70,
                    size: 48,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: SafeArea(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton.filled(
                      tooltip: 'Save / Share',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.download_rounded),
                      onPressed: () => _saveOrShareImage(dialogCtx),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(dialogCtx),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: () => _openFullScreen(context),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight, minWidth: 120),
          child: Image.network(
            imageUrl,
            fit: BoxFit.cover,
            width: double.infinity,
            loadingBuilder: (context, child, progress) {
              if (progress == null) return child;
              return Container(
                height: 150,
                color: colors.surfaceContainerHighest.withValues(alpha: 0.5),
                child: const Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.2),
                  ),
                ),
              );
            },
            errorBuilder: (_, _, _) => Container(
              height: 100,
              color: colors.surfaceContainerHighest.withValues(alpha: 0.5),
              child: Center(
                child: Icon(
                  Icons.broken_image_outlined,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
