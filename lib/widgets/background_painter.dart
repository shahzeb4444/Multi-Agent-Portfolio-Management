import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A static ambient background.
///
/// The previous version animated a field of blurred blobs. On Flutter web that
/// is a full-screen repaint every frame plus several blur passes, which is most
/// of why the old landing page felt heavy. This paints once: two soft radial
/// washes and a faint rule grid, inside a RepaintBoundary, with no controller.
class AmbientBackground extends StatelessWidget {
  const AmbientBackground({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return RepaintBoundary(
      child: CustomPaint(
        painter: _AmbientPainter(
          canvas: c.canvas,
          washA: c.jade.withValues(alpha: c.isDark ? 0.075 : 0.05),
          washB: c.brass.withValues(alpha: c.isDark ? 0.05 : 0.035),
          grid: c.ink.withValues(alpha: c.isDark ? 0.022 : 0.028),
        ),
        isComplex: false,
        willChange: false,
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _AmbientPainter extends CustomPainter {
  _AmbientPainter({
    required this.canvas,
    required this.washA,
    required this.washB,
    required this.grid,
  });

  final Color canvas;
  final Color washA;
  final Color washB;
  final Color grid;

  @override
  void paint(Canvas c, Size size) {
    c.drawRect(Offset.zero & size, Paint()..color = canvas);

    void wash(Offset centre, double radius, Color color) {
      c.drawCircle(
        centre,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: centre, radius: radius)),
      );
    }

    wash(Offset(size.width * 0.16, size.height * 0.06), size.width * 0.48, washA);
    wash(Offset(size.width * 0.92, size.height * 0.3), size.width * 0.36, washB);

    // A faint ledger grid. Financial products are made of ruled paper.
    final line = Paint()
      ..color = grid
      ..strokeWidth = 1;
    const step = 68.0;
    for (var x = 0.0; x < size.width; x += step) {
      c.drawLine(Offset(x, 0), Offset(x, size.height), line);
    }
    for (var y = 0.0; y < size.height; y += step) {
      c.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
  }

  @override
  bool shouldRepaint(_AmbientPainter old) =>
      old.canvas != canvas || old.washA != washA || old.grid != grid;
}
