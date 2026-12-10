import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// The Global Safaris La Quete emblem, presented as a physical object.
///
/// The logo is one piece of artwork and is never cut up: separating the lion
/// from the compass would mean redrawing branding we were given finished. Depth
/// comes instead from what sits around it - a shadow that lags behind the tilt,
/// a metallic sheen that travels across the gold, and a soft top-to-bottom
/// reveal that happens to run in the order the logo is built: compass, lion,
/// GLOBAL SAFARIS, La Quete, paw.
///
/// Everything sensor-driven lives inside this widget. The splash around it
/// rebuilds once, when it is first shown; tilting repaints only the transform.
class MotionLogo extends StatefulWidget {
  /// Rendered size of the logo box.
  final double size;

  /// Width over height of the artwork; wide marks get no blob shadow.
  final double aspect;

  /// How far the emblem may lean, in degrees. The brief asks for 10-12; more
  /// than that and it stops reading as a lit object and starts reading as a
  /// picture being rotated.
  final double maxTiltDegrees;

  /// Time the reveal takes before the logo becomes motion responsive.
  final Duration revealDuration;

  const MotionLogo({
    Key? key,
    this.size = 260,
    this.aspect = 1,
    this.maxTiltDegrees = 11,
    this.revealDuration = const Duration(milliseconds: 1500),
  }) : super(key: key);

  @override
  State<MotionLogo> createState() => _MotionLogoState();
}

// Two tickers are driven from here - the reveal controller and the frame loop
// that eases the tilt - so this is the plural mixin. The single one throws at
// runtime on the second, which analysis and compilation cannot see.
class _MotionLogoState extends State<MotionLogo>
    with TickerProviderStateMixin {
  static const String _logo = "assets/images/splash_screen.png";

  /// Where the emblem is leaning, in radians. A notifier rather than setState:
  /// a sensor delivers events far faster than anything else on this screen
  /// changes, and rebuilding the splash tree at that rate would be waste.
  final ValueNotifier<Offset> _tilt = ValueNotifier<Offset>(Offset.zero);

  StreamSubscription<AccelerometerEvent>? _sensor;
  Ticker? _ticker;

  /// Where the emblem is being asked to go, and where it actually is. The gap
  /// between the two is what gives it weight - it arrives late and settles
  /// rather than snapping.
  Offset _target = Offset.zero;
  Offset _current = Offset.zero;

  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: widget.revealDuration,
  );

  /// True once the reveal has finished and the sensor is allowed to drive.
  bool _live = false;

  @override
  void initState() {
    super.initState();
    _reveal.forward().whenComplete(() {
      if (mounted) {
        setState(() => _live = true);
        _listen();
      }
    });
    _ticker = createTicker(_onTick)..start();
  }

  /// Follows the accelerometer, and shrugs if there isn't one.
  ///
  /// A device with no accelerometer, a denied sensor, or a stream that throws
  /// leaves the emblem sitting flat and perfectly still - which is the normal
  /// splash. Nothing here is allowed to take the app down or strand it.
  void _listen() {
    try {
      _sensor = accelerometerEventStream(
        samplingPeriod: const Duration(milliseconds: 33), // ~30Hz is plenty
      ).listen(
        _onSensor,
        onError: (_) => _stopSensor(),
        cancelOnError: true,
      );
    } catch (_) {
      _stopSensor();
    }
  }

  void _stopSensor() {
    _sensor?.cancel();
    _sensor = null;
    _target = Offset.zero; // settle back to flat rather than freezing mid-lean
  }

  /// Turns a gravity reading into a lean.
  ///
  /// x is the left/right component and y the forward/back one; both are divided
  /// by gravity so the result is roughly -1..1 before clamping, which keeps the
  /// mapping the same whichever way up the phone is held.
  void _onSensor(AccelerometerEvent event) {
    const double gravity = 9.81;
    final double lean = widget.maxTiltDegrees * math.pi / 180.0;

    // y is offset by gravity because a phone held upright reads about -9.8
    // on that axis; without it the emblem would sit permanently tipped.
    final double x = (event.x / gravity).clamp(-1.0, 1.0);
    final double y = ((event.y + gravity) / gravity).clamp(-1.0, 1.0);

    _target = Offset(-y * lean, -x * lean);
  }

  /// Eases the emblem towards the target once per frame.
  ///
  /// Framerate-independent damping: the same fraction of the remaining distance
  /// is covered per second whatever the display is doing, so it feels identical
  /// at 60Hz and 120Hz. This is also where sensor noise dies - a jittery
  /// reading moves the target, but the emblem only ever chases it slowly.
  Duration _last = Duration.zero;
  void _onTick(Duration elapsed) {
    final double dt =
        ((elapsed - _last).inMicroseconds / 1000000.0).clamp(0.0, 0.05);
    _last = elapsed;
    if (dt <= 0) return;

    const double responsiveness = 6.0; // higher follows faster, feels lighter
    final double t = 1 - math.exp(-responsiveness * dt);

    final Offset next = Offset(
      _current.dx + (_target.dx - _current.dx) * t,
      _current.dy + (_target.dy - _current.dy) * t,
    );

    // Below a thousandth of a radian nobody can see the difference, and
    // repainting for it is pure cost.
    if ((next - _current).distance < 0.0005) return;
    _current = next;
    _tilt.value = next;
  }

  @override
  void dispose() {
    _sensor?.cancel();
    _sensor = null;
    _ticker?.dispose();
    _reveal.dispose();
    _tilt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double size = widget.size;
    // Decoded once, at the size it is drawn. The source art is 2000px square;
    // decoding it at full size would hold about 16MB for a 260px logo.
    final double dpr = MediaQuery.of(context).devicePixelRatio;
    final int decodeWidth = (size * dpr).round();

    return SizedBox(
      width: size,
      height: size / widget.aspect * 1.08, // room for the shadow to fall below
      child: AnimatedBuilder(
        animation: _reveal,
        builder: (context, _) {
          final double reveal = Curves.easeOutCubic.transform(_reveal.value);

          return ValueListenableBuilder<Offset>(
            valueListenable: _tilt,
            builder: (context, tilt, __) {
              final double rotateX = tilt.dx;
              final double rotateY = tilt.dy;

              return Stack(
                alignment: Alignment.center,
                children: [
                  if (widget.aspect < 1.5) _shadow(size, rotateX, rotateY, reveal),
                  Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      // Perspective: without it the rotations are an affine
                      // squash and the thing looks like a rotated picture.
                      ..setEntry(3, 2, 0.0012)
                      ..rotateX(rotateX)
                      ..rotateY(rotateY)
                      // Rises into place rather than appearing at full size.
                      ..scale(0.92 + 0.08 * reveal),
                    child: Opacity(
                      opacity: reveal.clamp(0.0, 1.0),
                      child: _logoWithSheen(size, decodeWidth, rotateX, rotateY,
                          reveal),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  /// The ground the emblem floats above.
  ///
  /// It leans the opposite way and by less, which is what a shadow does when
  /// the object above it moves and the light does not.
  Widget _shadow(double size, double rotateX, double rotateY, double reveal) {
    final double dx = -rotateY * 90;
    final double dy = -rotateX * 60;

    return Transform.translate(
      offset: Offset(dx, size * 0.06 + dy),
      child: Opacity(
        opacity: 0.45 * reveal,
        child: Container(
          width: size * 0.72,
          height: size * 0.16,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(size),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.55),
                blurRadius: size * 0.18,
                spreadRadius: size * 0.01,
              ),
            ],
            color: Colors.black.withOpacity(0.35),
          ),
        ),
      ),
    );
  }

  /// The artwork, its reveal, and the sheen that travels over the gold.
  Widget _logoWithSheen(
      double size, int decodeWidth, double rotateX, double rotateY, double reveal) {
    final Widget art = Image.asset(
      _logo,
      width: size,
      height: size / widget.aspect,
      fit: BoxFit.contain,
      cacheWidth: decodeWidth,
      filterQuality: FilterQuality.medium,
      // A missing asset must not take the splash down with it.
      errorBuilder: (context, error, stack) => const SizedBox.shrink(),
    );

    // The reveal: a soft-edged wipe from the top down. The logo is built
    // compass, lion, wordmark, script, paw from top to bottom, so revealing it
    // in that direction gives the sequence the brief asks for without ever
    // cutting the artwork into pieces.
    final Widget revealed = ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (Rect bounds) {
        final double edge = reveal * 1.25; // past 1 so nothing stays faded
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [Colors.white, Colors.white, Colors.transparent],
          stops: [
            0.0,
            (edge - 0.18).clamp(0.0, 1.0),
            edge.clamp(0.0, 1.0),
          ],
        ).createShader(bounds);
      },
      child: art,
    );

    if (!_live) return revealed;

    // Metallic sheen: a band of light that slides across as the phone leans.
    // srcATop keeps it inside the artwork's own alpha, so it lights the lion
    // and the compass and never spills onto the background.
    final double sweep = (rotateY / (widget.maxTiltDegrees * math.pi / 180.0))
        .clamp(-1.0, 1.0);
    final double lift = (rotateX / (widget.maxTiltDegrees * math.pi / 180.0))
        .clamp(-1.0, 1.0);

    return ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (Rect bounds) {
        final double centre = 0.5 + sweep * 0.45;
        return LinearGradient(
          begin: Alignment(-1, -1 + lift * 0.4),
          end: Alignment(1, 1 + lift * 0.4),
          colors: [
            Colors.transparent,
            Colors.white.withOpacity(0.16),
            Colors.white.withOpacity(0.30),
            Colors.white.withOpacity(0.16),
            Colors.transparent,
          ],
          stops: [
            (centre - 0.34).clamp(0.0, 1.0),
            (centre - 0.14).clamp(0.0, 1.0),
            centre.clamp(0.0, 1.0),
            (centre + 0.14).clamp(0.0, 1.0),
            (centre + 0.34).clamp(0.0, 1.0),
          ],
        ).createShader(bounds);
      },
      child: revealed,
    );
  }
}
