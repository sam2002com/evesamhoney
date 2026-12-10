import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Faint honeycomb. Full screens fade it out towards the middle; headers
/// keep it clear behind the title and let it build towards the right.
class HoneycombPainter extends CustomPainter {
  const HoneycombPainter({this.header = false, this.glint, this.seed = 0, this.drop}) : super(repaint: glint);

  final bool header;

  /// 0 to 1 while a few random cells catch the light.
  final Animation<double>? glint;

  /// Picks which cells those are.
  final int seed;

  /// For bars at the foot of the screen: how far the screen continues below
  /// this canvas. Rows are laid from the screen's edge so stacked bars join up.
  final double? drop;

  @override
  void paint(Canvas canvas, Size size) {
    final r = header ? 20.0 : 30.0;
    final w = math.sqrt(3) * r;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final cells = <MapEntry<Path, Offset>>[];
    for (var row = 0; row * r * 1.5 <= size.height + (drop ?? 0) + r; row++) {
      final y = drop == null ? row * r * 1.5 : size.height + drop! - row * r * 1.5;
      if (y < -r || y > size.height + r) continue;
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
        // Only whole cells clear of the title take the shimmer.
        if (strength > 0.1 && x < size.width - r && (drop != null ? y > 0 && y < size.height : y > r / 2 && y < size.height - r / 2)) cells.add(MapEntry(path, Offset(x, y)));
      }
    }
    _shimmer(canvas, cells, r);
  }

  /// A band of light runs once around each chosen cell's edges.
  void _shimmer(Canvas canvas, List<MapEntry<Path, Offset>> cells, double r) {
    final t = glint?.value ?? 0;
    if (t <= 0 || t >= 1 || cells.isEmpty) return;
    final random = math.Random(seed);
    // Gentler on the bottom bars, where labels sit on top.
    final fade = math.sin(math.pi * t) * (drop == null ? 1 : 0.6);
    const light = Color(0xFFFFE7A8);
    for (var n = math.min(2 + random.nextInt(3), cells.length); n > 0; n--) {
      final cell = cells.removeAt(random.nextInt(cells.length));
      final shader = SweepGradient(
        colors: [light.withValues(alpha: 0), light.withValues(alpha: 0.9 * fade), light.withValues(alpha: 0)],
        stops: const [0.0, 0.18, 0.4],
        tileMode: TileMode.decal,
        transform: GradientRotation(2 * math.pi * (t + random.nextDouble())),
      ).createShader(Rect.fromCircle(center: cell.value, radius: r));
      canvas.drawPath(
          cell.key,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = light.withValues(alpha: 0.28 * fade));
      canvas.drawPath(
          cell.key,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..shader = shader);
    }
  }

  @override
  bool shouldRepaint(HoneycombPainter oldDelegate) => oldDelegate.header != header || oldDelegate.seed != seed || oldDelegate.drop != drop;
}

/// `AppBar.flexibleSpace` for every screen's top bar.
class HoneycombBar extends StatelessWidget {
  const HoneycombBar({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) =>
      const ClipRect(child: CustomPaint(painter: HoneycombPainter(header: true), child: SizedBox.expand()));
}

/// The header comb whose edges shimmer now and then, in different places each
/// time. Stays still when the phone asks for reduced motion.
class ShimmerHoneycomb extends StatefulWidget {
  final Widget child;
  final double? drop;
  const ShimmerHoneycomb({Key? key, required this.child, this.drop}) : super(key: key);

  @override
  State<ShimmerHoneycomb> createState() => _ShimmerHoneycombState();
}

class _ShimmerHoneycombState extends State<ShimmerHoneycomb> with SingleTickerProviderStateMixin {
  late final _glint = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  final _random = math.Random();
  Timer? _next;
  int _seed = 0;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  void _schedule() {
    _next = Timer(Duration(milliseconds: 1200 + _random.nextInt(2800)), () {
      if (!mounted) return;
      if (!MediaQuery.of(context).disableAnimations) {
        setState(() => _seed = _random.nextInt(1 << 31));
        _glint.forward(from: 0);
      }
      _schedule();
    });
  }

  @override
  void dispose() {
    _next?.cancel();
    _glint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ClipRect(child: CustomPaint(painter: HoneycombPainter(header: true, glint: _glint, seed: _seed, drop: widget.drop), child: widget.child));
}
