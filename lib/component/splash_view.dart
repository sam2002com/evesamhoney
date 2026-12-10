import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'honeycomb.dart';
import 'motion_logo.dart';
import 'system_bar.dart';

/// What the splash looks like. Start-up work stays in the splash state in main.
class SplashView extends StatelessWidget {
  const SplashView({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // The wordmark fills the plate, capped so it stays modest on tablets.
    final width = math.min(280.0, MediaQuery.of(context).size.width * 0.64);
    return FullBleed(child: Material(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: AppColors.headerGradient),
        ),
        child: CustomPaint(
          painter: const HoneycombPainter(),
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
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.xl),
                    color: Colors.white,
                    boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 24, offset: Offset(0, 8))],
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
    ));
  }
}
