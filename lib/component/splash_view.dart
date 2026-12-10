import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'motion_logo.dart';

/// What the splash looks like. Start-up work stays in the splash state in main.
class SplashView extends StatelessWidget {
  const SplashView({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // The wordmark fills the plate, capped so it stays modest on tablets.
    final width = math.min(320.0, MediaQuery.of(context).size.width - 96);
    return Material(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: AppColors.headerGradient),
        ),
        child: CustomPaint(
          painter: const _Honeycomb(),
          child: SafeArea(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, v, child) => Opacity(
                opacity: v,
                child: Transform.translate(offset: Offset(0, 16 * (1 - v)), child: child),
              ),
              child: Column(children: [
                const Spacer(flex: 3),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 28),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.xl),
                    color: Colors.white,
                    boxShadow: [BoxShadow(color: AppColors.gold.withValues(alpha: 0.45), blurRadius: 60, spreadRadius: 6)],
                  ),
                  child: MotionLogo(size: width, aspect: 667 / 237),
                ),
                const SizedBox(height: 32),
                Container(width: 44, height: 3, decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(2))),
                const SizedBox(height: 12),
                const Text('From hive to jar, traced and managed',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: Colors.white70)),
                const Spacer(flex: 3),
                SizedBox(
                  width: 140,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: const LinearProgressIndicator(minHeight: 3, color: AppColors.gold, backgroundColor: Colors.white24),
                  ),
                ),
                const SizedBox(height: 28),
                const Text('Powered by', style: TextStyle(fontSize: 11, letterSpacing: 1.2, color: Colors.white60)),
                const SizedBox(height: 8),
                Image.asset('assets/images/powered_by.png', height: 72, semanticLabel: 'EveSam Technologies'),
                const SizedBox(height: 20),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Faint honeycomb fading out from the top and bottom edges.
class _Honeycomb extends CustomPainter {
  const _Honeycomb();

  @override
  void paint(Canvas canvas, Size size) {
    const r = 30.0;
    final w = math.sqrt(3) * r;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var row = 0; row * r * 1.5 <= size.height + r; row++) {
      final y = row * r * 1.5;
      // Strongest at the edges, gone behind the emblem.
      final edge = (y / size.height - 0.5).abs() * 2;
      paint.color = AppColors.gold.withValues(alpha: 0.16 * math.max(0, edge - 0.35));
      for (var col = 0; col * w <= size.width + w; col++) {
        final x = col * w + (row.isOdd ? w / 2 : 0);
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
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
