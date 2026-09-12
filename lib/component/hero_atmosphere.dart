import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/material.dart';

/// Weather over the safari hero.
///
/// The hero used to be a flat block of colour behind a photograph. This puts
/// air into it - rain, a little mist, a shift in the light - without touching
/// anything the traveller reads or taps. Everything here is painted behind the
/// greeting, the search bar and the white sheet, so the content above it is as
/// legible as it ever was.
///
/// It is deliberately cheap. One controller, one canvas, two draw calls for the
/// whole rainfall, and no blur, shadow or clip anywhere - those are what make an
/// effect like this cost real frames on a mid-range Android.

/// How bright the scene is. Distinct from whether it is raining, because rain
/// at noon and rain at dusk are not the same picture.
enum HeroLight { day, sunset, night }

/// The four states the brief names. A convenience over [HeroAtmosphereSpec] for
/// callers that think in whole conditions.
enum HeroCondition { rain, sun, sunset, night }

@immutable
class HeroAtmosphereSpec {
  final HeroLight light;
  final bool raining;

  const HeroAtmosphereSpec({required this.light, required this.raining});

  factory HeroAtmosphereSpec.of(HeroCondition condition) {
    switch (condition) {
      case HeroCondition.rain:
        return const HeroAtmosphereSpec(light: HeroLight.day, raining: true);
      case HeroCondition.sun:
        return const HeroAtmosphereSpec(light: HeroLight.day, raining: false);
      case HeroCondition.sunset:
        return const HeroAtmosphereSpec(light: HeroLight.sunset, raining: false);
      case HeroCondition.night:
        return const HeroAtmosphereSpec(light: HeroLight.night, raining: false);
    }
  }

  @override
  bool operator ==(Object other) =>
      other is HeroAtmosphereSpec &&
      other.light == light &&
      other.raining == raining;

  @override
  int get hashCode => Object.hash(light, raining);
}

/// Decides what the hero is doing.
///
/// There is no weather service in this project - not in the app and not in the
/// API - so nothing here invents one. The light comes from the device clock,
/// which is real: at seven in the evening the hero is genuinely at dusk.
///
/// The rain is scenery, not a forecast. [rainByDefault] turns it off in one
/// place, and [setFromWeather] is the single seam a real feed plugs into, after
/// which the clock only decides the light.
class HeroConditions {
  HeroConditions._();

  /// Scenery, not a forecast. Set false and the hero is simply clear.
  static const bool rainByDefault = true;

  static HeroAtmosphereSpec? _fromFeed;

  /// Wire a real weather source in here and the hero follows it. Pass null to
  /// go back to the clock.
  static void setFromWeather(HeroAtmosphereSpec? spec) {
    _fromFeed = spec;
  }

  static HeroLight lightAt(DateTime now) {
    final hour = now.hour;
    if (hour >= 20 || hour < 5) return HeroLight.night;
    if (hour >= 17) return HeroLight.sunset;
    return HeroLight.day;
  }

  static HeroAtmosphereSpec current({DateTime? now}) {
    final feed = _fromFeed;
    if (feed != null) return feed;
    return HeroAtmosphereSpec(
      light: lightAt(now ?? DateTime.now()),
      raining: rainByDefault,
    );
  }
}

class HeroAtmosphere extends StatefulWidget {
  final HeroAtmosphereSpec spec;

  /// The hero's own scroll view, when it has one. Used only to stop animating
  /// once the hero has scrolled out of sight - a hero nobody can see should not
  /// be costing frames.
  final ScrollController? scrollController;

  /// How far down the page the hero stops being visible.
  final double visibleUntil;

  const HeroAtmosphere({
    super.key,
    required this.spec,
    this.scrollController,
    this.visibleUntil = 320,
  });

  @override
  State<HeroAtmosphere> createState() => _HeroAtmosphereState();
}

class _HeroAtmosphereState extends State<HeroAtmosphere>
    with SingleTickerProviderStateMixin {
  /// Ten seconds, and every drop's speed is a whole number of cycles within it,
  /// so the loop closes with no jump.
  static const int _loopSeconds = 10;

  late final AnimationController _ticker;
  late final _Rainfall _rain;
  bool _running = true;

  @override
  void initState() {
    super.initState();
    _rain = _Rainfall(math.Random(7));
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: _loopSeconds),
    );
    if (widget.spec.raining) _ticker.repeat();
    widget.scrollController?.addListener(_onScroll);
  }

  /// Paused rather than merely off-screen: a repeating controller keeps asking
  /// for frames even with nothing to show.
  void _onScroll() {
    final offset = widget.scrollController?.offset ?? 0;
    final shouldRun = offset < widget.visibleUntil;
    if (shouldRun == _running) return;
    _running = shouldRun;
    if (!widget.spec.raining) return;
    if (shouldRun) {
      _ticker.repeat();
    } else {
      _ticker.stop();
    }
  }

  @override
  void didUpdateWidget(covariant HeroAtmosphere old) {
    super.didUpdateWidget(old);
    if (old.spec.raining != widget.spec.raining) {
      if (widget.spec.raining && _running) {
        _ticker.repeat();
      } else {
        _ticker.stop();
      }
    }
    if (old.scrollController != widget.scrollController) {
      old.scrollController?.removeListener(_onScroll);
      widget.scrollController?.addListener(_onScroll);
    }
  }

  @override
  void dispose() {
    widget.scrollController?.removeListener(_onScroll);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Somebody who has asked the system for less motion gets the atmosphere
    // without the movement: one still frame, no ticker.
    final still = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (still && _ticker.isAnimating) _ticker.stop();

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ticker,
        builder: (context, _) {
          return CustomPaint(
            painter: _HeroAtmospherePainter(
              spec: widget.spec,
              rain: _rain,
              seconds: _ticker.value * _loopSeconds,
              animate: !still,
            ),
            isComplex: false,
            willChange: widget.spec.raining && !still,
            child: const SizedBox.expand(),
          );
        },
      ),
    );
  }
}

/// The drops, worked out once.
///
/// Two layers: most of the rain is far away - short, faint, slow - and a few
/// streaks fall close to the lens. That difference is what stops it reading as
/// a screensaver.
class _Rainfall {
  static const int farCount = 96;
  static const int nearCount = 12;

  final Float32List farX = Float32List(farCount);
  final Float32List farY = Float32List(farCount);
  final Float32List farSpeed = Float32List(farCount);
  final Float32List farLen = Float32List(farCount);

  final Float32List nearX = Float32List(nearCount);
  final Float32List nearY = Float32List(nearCount);
  final Float32List nearSpeed = Float32List(nearCount);
  final Float32List nearLen = Float32List(nearCount);

  /// Reused every frame so a moving hero allocates nothing.
  final Float32List farPoints = Float32List(farCount * 4);
  final Float32List nearPoints = Float32List(nearCount * 4);

  _Rainfall(math.Random rnd) {
    for (var i = 0; i < farCount; i++) {
      farX[i] = rnd.nextDouble();
      farY[i] = rnd.nextDouble();
      // Whole cycles per loop, so the wrap is invisible.
      farSpeed[i] = (6 + rnd.nextInt(5)) / _HeroAtmospherePainter.loopSeconds;
      farLen[i] = 0.025 + rnd.nextDouble() * 0.025;
    }
    for (var i = 0; i < nearCount; i++) {
      nearX[i] = rnd.nextDouble();
      nearY[i] = rnd.nextDouble();
      nearSpeed[i] = (12 + rnd.nextInt(4)) / _HeroAtmospherePainter.loopSeconds;
      nearLen[i] = 0.06 + rnd.nextDouble() * 0.04;
    }
  }
}

class _HeroAtmospherePainter extends CustomPainter {
  static const double loopSeconds = 10;

  /// Rain falls a little off vertical. Anything more reads as wind, not weather.
  static const double _slant = 0.16;

  final HeroAtmosphereSpec spec;
  final _Rainfall rain;
  final double seconds;
  final bool animate;

  _HeroAtmospherePainter({
    required this.spec,
    required this.rain,
    required this.seconds,
    required this.animate,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;

    _paintDepth(canvas, rect);
    _paintMist(canvas, rect);
    if (spec.light == HeroLight.night) _paintStars(canvas, rect);
    // The corners fall away from the landscape and the haze - but not from the
    // rain, which is the nearest thing to the lens and goes on last. Vignetting
    // the rain was what made it vanish on the phone.
    _paintVignette(canvas, rect);
    if (spec.raining) _paintRain(canvas, rect);
  }

  /// A wash that darkens the corners and lifts the horizon, so the flat green
  /// reads as distance rather than paint.
  void _paintDepth(Canvas canvas, Rect rect) {
    final Color top;
    final Color bottom;
    switch (spec.light) {
      case HeroLight.day:
        top = const Color(0x2E00180A);
        bottom = const Color(0x14DFF3E4);
        break;
      case HeroLight.sunset:
        // The gold is the brand's own accent, so dusk still looks like LaQuete.
        top = const Color(0x4D130A02);
        bottom = const Color(0x5CD09E5F);
        break;
      case HeroLight.night:
        top = const Color(0x8A000400);
        bottom = const Color(0x4D041428);
        break;
    }
    // The hour, evenly, before any shaping. A gradient alone never convinced:
    // it left the middle of the frame at full daylight whatever the clock said.
    final scrim = spec.light == HeroLight.night
        ? const Color(0x66020A06)
        : spec.light == HeroLight.sunset
            ? const Color(0x2E3A1F06)
            : const Color(0x00000000);
    if (scrim.a > 0) canvas.drawRect(rect, Paint()..color = scrim);

    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, const Color(0x00000000), bottom],
          stops: const [0, 0.55, 1],
        ).createShader(rect),
    );
  }

  /// The corners fall away and the middle keeps the light. One radial gradient -
  /// no blur, which is how a vignette is usually done and why it usually costs.
  void _paintVignette(Canvas canvas, Rect rect) {
    final edge = spec.light == HeroLight.night
        ? const Color(0x73000000)
        : spec.light == HeroLight.sunset
            ? const Color(0x4A0C0600)
            : const Color(0x3D001005);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.15),
          radius: 0.95,
          colors: [const Color(0x00000000), const Color(0x00000000), edge],
          stops: const [0, 0.55, 1],
        ).createShader(rect),
    );
  }

  /// Two bands of haze drifting across the middle distance. Gradients rather
  /// than blurred shapes - a blur here is the single most expensive thing this
  /// widget could do, and looks no better at this opacity.
  void _paintMist(Canvas canvas, Rect rect) {
    final drift = animate ? math.sin(seconds / loopSeconds * 2 * math.pi) : 0.0;
    final tint = spec.light == HeroLight.sunset
        ? const Color(0x1FE8C79A)
        : spec.light == HeroLight.night
            ? const Color(0x16A8C0D8)
            : const Color(0x1FDCEBDD);

    for (var band = 0; band < 2; band++) {
      final height = rect.height * (band == 0 ? 0.26 : 0.18);
      final top = rect.height * (band == 0 ? 0.42 : 0.64);
      // The far band drifts less, which is all parallax really is.
      final shift = drift * (band == 0 ? 8 : 16);
      final area = Rect.fromLTWH(
        rect.left - 20 + shift,
        top,
        rect.width + 40,
        height,
      );
      canvas.drawRect(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              const Color(0x00000000),
              tint,
              const Color(0x00000000),
            ],
            stops: band == 0 ? const [0, 0.45, 1] : const [0, 0.6, 1],
          ).createShader(area),
      );
    }
  }

  /// A handful of stars, only at night, only in the top third where no text
  /// sits. Points, not circles: one draw call for all of them.
  void _paintStars(Canvas canvas, Rect rect) {
    final points = Float32List(24 * 2);
    final rnd = math.Random(11);
    for (var i = 0; i < 24; i++) {
      points[i * 2] = rnd.nextDouble() * rect.width;
      points[i * 2 + 1] = rnd.nextDouble() * rect.height * 0.34;
    }
    canvas.drawRawPoints(
      PointMode.points,
      points,
      Paint()
        ..color = const Color(0x4CFFFFFF)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
  }

  void _paintRain(Canvas canvas, Rect rect) {
    _paintLayer(
      canvas,
      rect,
      x: rain.farX,
      y: rain.farY,
      speed: rain.farSpeed,
      len: rain.farLen,
      points: rain.farPoints,
      paint: Paint()
        ..color = spec.light == HeroLight.night
            ? const Color(0x3DCFE0EE)
            : const Color(0x3DE8F3EA)
        ..strokeWidth = 0.8
        ..strokeCap = StrokeCap.round,
    );
    _paintLayer(
      canvas,
      rect,
      x: rain.nearX,
      y: rain.nearY,
      speed: rain.nearSpeed,
      len: rain.nearLen,
      points: rain.nearPoints,
      paint: Paint()
        ..color = spec.light == HeroLight.sunset
            ? const Color(0x6BF0DCC0)
            : const Color(0x6BF7FBF8)
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );
  }

  /// One layer of rainfall as a single list of line ends, so the whole layer is
  /// one call into the engine however many drops it holds.
  void _paintLayer(
    Canvas canvas,
    Rect rect, {
    required Float32List x,
    required Float32List y,
    required Float32List speed,
    required Float32List len,
    required Float32List points,
    required Paint paint,
  }) {
    final count = x.length;
    for (var i = 0; i < count; i++) {
      // Wrapped in normalised space, so a drop leaving the bottom is the same
      // drop arriving at the top.
      var fy = y[i] + (animate ? seconds * speed[i] : 0);
      fy -= fy.floorToDouble();
      final length = len[i] * rect.height;
      final top = fy * (rect.height + length) - length;
      final left = x[i] * rect.width;

      points[i * 4] = left;
      points[i * 4 + 1] = top;
      points[i * 4 + 2] = left + length * _slant;
      points[i * 4 + 3] = top + length;
    }
    canvas.drawRawPoints(PointMode.lines, points, paint);
  }

  @override
  bool shouldRepaint(covariant _HeroAtmospherePainter old) =>
      old.seconds != seconds || old.spec != spec || old.animate != animate;
}
