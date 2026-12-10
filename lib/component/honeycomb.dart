import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Faint honeycomb. Full screens fade it out towards the middle; headers
/// keep it clear behind the title and let it build towards the right.
class HoneycombPainter extends CustomPainter {
  const HoneycombPainter({this.header = false});

  final bool header;

  @override
  void paint(Canvas canvas, Size size) {
    final r = header ? 20.0 : 30.0;
    final w = math.sqrt(3) * r;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var row = 0; row * r * 1.5 <= size.height + r; row++) {
      final y = row * r * 1.5;
      for (var col = 0; col * w <= size.width + w; col++) {
        final x = col * w + (row.isOdd ? w / 2 : 0);
        final strength = header ? x / size.width - 0.35 : (y / size.height - 0.5).abs() * 2 - 0.35;
        if (strength <= 0) continue;
        paint.color = AppColors.gold.withValues(alpha: math.min(1, (header ? 0.28 : 0.16) * strength));
        final path = Path();
        for (var i = 0; i < 6; i++) {
          final a = math.pi / 180 * (60 * i - 30);
          final p = Offset(x + r * math.cos(a), y + r * math.sin(a));
          i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
        }
        canvas.drawPath(path..close(), paint);
      }
    }
  }

  @override
  bool shouldRepaint(HoneycombPainter oldDelegate) => oldDelegate.header != header;
}

/// `AppBar.flexibleSpace` for every screen's top bar.
class HoneycombBar extends StatelessWidget {
  const HoneycombBar({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) =>
      const ClipRect(child: CustomPaint(painter: HoneycombPainter(header: true), child: SizedBox.expand()));
}
