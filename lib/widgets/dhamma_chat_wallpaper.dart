import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Zero-KB custom-painted subtle Dhamma chat wallpapers (Bodhi leaf, Lotus
/// petals, Warm parchment) designed so transparent Viber-style Pāḷi stickers
/// pop cleanly in both light and dark modes.
class DhammaChatWallpaper extends StatelessWidget {
  final String themeId;
  final Widget child;

  const DhammaChatWallpaper({
    super.key,
    required this.themeId,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = resolveDhammaWallpaperBg(themeId, isDark);
    final patternColor = resolveDhammaPatternColor(themeId, isDark);

    return ColoredBox(
      color: bgColor ?? Colors.transparent,
      child: patternColor == null
          ? child
          : CustomPaint(
              painter: _DhammaPatternPainter(
                pattern: themeId,
                color: patternColor,
              ),
              child: child,
            ),
    );
  }
}

Color? resolveDhammaWallpaperBg(String themeId, bool isDark) {
  return switch (themeId) {
    'gold' => isDark ? const Color(0xFF221C13) : const Color(0xFFFFF8E8),
    'lotus' => isDark ? const Color(0xFF23161C) : const Color(0xFFFFF2F6),
    'forest' => isDark ? const Color(0xFF13211A) : const Color(0xFFEFF9F3),
    'midnight' => isDark ? const Color(0xFF101725) : const Color(0xFFEDF2FA),
    'bodhi' => isDark ? const Color(0xFF1C1812) : const Color(0xFFFBF5E9),
    'lotus_art' => isDark ? const Color(0xFF20151A) : const Color(0xFFFDF2F4),
    _ => null,
  };
}

Color? resolveDhammaPatternColor(String themeId, bool isDark) {
  return switch (themeId) {
    'bodhi' || 'gold' || 'forest' => (isDark
        ? const Color(0xFFD4A857)
        : const Color(0xFF9C7B3B))
        .withValues(alpha: isDark ? 0.065 : 0.06),
    'lotus_art' || 'lotus' => (isDark
        ? const Color(0xFFF09AB0)
        : const Color(0xFFB85472))
        .withValues(alpha: isDark ? 0.065 : 0.055),
    'midnight' => (isDark
        ? const Color(0xFF93C5FD)
        : const Color(0xFF475569))
        .withValues(alpha: isDark ? 0.055 : 0.045),
    _ => null,
  };
}

class _DhammaPatternPainter extends CustomPainter {
  final String pattern;
  final Color color;

  const _DhammaPatternPainter({required this.pattern, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;

    final spacing = 74.0;
    final cols = (size.width / spacing).ceil() + 1;
    final rows = (size.height / spacing).ceil() + 1;

    final useLotus = pattern == 'lotus_art' || pattern == 'lotus';
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final offsetX = (r.isEven ? 0.0 : spacing * 0.5);
        final cx = c * spacing + offsetX;
        final cy = r * spacing + 16;
        canvas.save();
        canvas.translate(cx, cy);
        canvas.rotate(((r + c) % 3 - 1) * 0.16);
        if (useLotus) {
          _drawLotus(canvas, paint);
        } else {
          _drawBodhiLeaf(canvas, paint);
        }
        canvas.restore();
      }
    }
  }

  void _drawBodhiLeaf(Canvas canvas, Paint paint) {
    final path = Path()
      ..moveTo(0, -13)
      ..cubicTo(11, -3, 12, 7, 0, 12)
      ..cubicTo(-12, 7, -11, -3, 0, -13)
      ..close();
    canvas.drawPath(path, paint);
    canvas.drawLine(const Offset(0, -10), const Offset(0, 15), paint);
    canvas.drawLine(const Offset(0, -1), const Offset(5, 3), paint);
    canvas.drawLine(const Offset(0, -1), const Offset(-5, 3), paint);
  }

  void _drawLotus(Canvas canvas, Paint paint) {
    for (var i = 0; i < 6; i++) {
      canvas.save();
      canvas.rotate(i * math.pi / 3);
      final petal = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(6, -8, 0, -14)
        ..quadraticBezierTo(-6, -8, 0, 0)
        ..close();
      canvas.drawPath(petal, paint);
      canvas.restore();
    }
    canvas.drawCircle(Offset.zero, 2.5, paint);
  }

  @override
  bool shouldRepaint(covariant _DhammaPatternPainter oldDelegate) =>
      oldDelegate.pattern != pattern || oldDelegate.color != color;
}
