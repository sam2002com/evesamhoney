import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';

/// The homepage header compass - assets/images/compass.png, turning to track
/// true north. North is drawn pointing straight up in the source artwork.
///
/// Flutter's rotation is clockwise for a positive angle, and compass heading
/// is also measured clockwise from north, so showing which way the device is
/// really facing means turning the dial the opposite way of the heading: as
/// the device turns away from north, the dial turns back by the same amount,
/// keeping its "N" pointing at true north rather than following the device
/// round - the way a real compass face behaves in your hand.
class CompassDial extends StatefulWidget {
  final double size;

  const CompassDial({Key? key, this.size = 50}) : super(key: key);

  @override
  State<CompassDial> createState() => _CompassDialState();
}

class _CompassDialState extends State<CompassDial> {
  StreamSubscription<CompassEvent>? _sub;

  /// Continuous (unwrapped) degrees turned so far, not clamped to 0-360, so
  /// crossing the north seam is a short extra step rather than the dial
  /// spinning almost all the way round the other way to get back to 0.
  double _turnedDegrees = 0;
  bool _haveReading = false;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  /// A device with no magnetometer, a denied sensor, or a stream that
  /// throws leaves the dial sitting at its drawn orientation - the header
  /// must never go down because a sensor isn't there.
  void _listen() {
    try {
      final events = FlutterCompass.events;
      if (events == null) return;
      _sub = events.listen(_onEvent, onError: (_) {}, cancelOnError: false);
    } catch (_) {
      // Nothing to clean up - _sub was never assigned.
    }
  }

  void _onEvent(CompassEvent event) {
    final double? heading = event.heading;
    if (heading == null || !mounted) return;
    final double target = heading % 360;
    final double current = _turnedDegrees % 360;
    double delta = target - current;
    if (delta > 180) delta -= 360;
    if (delta < -180) delta += 360;
    setState(() {
      _turnedDegrees += delta;
      _haveReading = true;
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedRotation(
        turns: _haveReading ? -_turnedDegrees / 360 : 0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        child: Image.asset(
          "assets/images/compass.png",
          width: widget.size,
          height: widget.size,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stack) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}
