import 'dart:async';
import 'dart:convert';

import 'package:geolocator/geolocator.dart';

import '../../config.dart';
import '../../httpclient.dart';

final HttpClient _httpClient = HttpClient();

/// Reports the traveller's position, for the "in Kenya" gate on trip talk.
///
/// This is the only thing location is used for in the app, and the server keeps
/// one row per traveller which it overwrites — there is no location history and
/// nothing else reads it. Because of that this is deliberately not a background
/// tracker: it runs when the traveller opens a booking, and not otherwise.
///
/// Every failure is silent. A refused permission, disabled location services or
/// a fix that never arrives all leave the gate closed, which the talk screen
/// already explains in words. Nothing here should interrupt what the traveller
/// was actually doing.
class PositionReporter {
  static DateTime? _lastSent;

  /// At most once every ten minutes: the gate only needs to know which country
  /// they are in, and a GPS fix is expensive on a phone in a park.
  static const Duration _minInterval = Duration(minutes: 10);

  /// Live reporting while a guide is out on a tour.
  ///
  /// Deliberately independent of the itinerary: a vehicle is worth seeing on
  /// the operations map whether or not the guide has remembered to start a
  /// stop, and the whole point of the map is the trips where something has
  /// gone off plan.
  ///
  /// Foreground only. Tracking a device with the app closed needs a foreground
  /// service and an ongoing notification, which is a bigger decision than a
  /// map pin - so this reports while a guide has the app open and stops when
  /// they do not.
  static Timer? _live;
  static const Duration _liveInterval = Duration(minutes: 1);

  static void startLive() {
    if (_live != null) return;
    reportNow();
    _live = Timer.periodic(_liveInterval, (_) => reportNow());
  }

  static void stopLive() {
    _live?.cancel();
    _live = null;
  }

  /// Reports regardless of the ten-minute throttle that [reportIfDue] applies:
  /// a fleet map wants the current position, not one from ten minutes ago.
  static Future<void> reportNow() async {
    _lastSent = null;
    await reportIfDue();
  }

  static Future<void> reportIfDue() async {
    final last = _lastSent;
    if (last != null && DateTime.now().difference(last) < _minInterval) {
      return;
    }

    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }

      // Low accuracy on purpose: this answers a country-sized question, and
      // asking for a precise fix costs battery and takes far longer.
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.low,
        timeLimit: const Duration(seconds: 20),
      );

      final body = jsonEncode({
        "HTTP_USER_AGENT": "ANDROID",
        "act": "get_tourism",
        "do": "report_position",
        "imei": Globals.deviceid,
        "latitude": position.latitude,
        "longitude": position.longitude,
        "accuracy": position.accuracy,
      });

      await _httpClient.postPage(
        "${Globals.server}get_tourism.php",
        "rid=$body",
        {"Content-Type": "application/x-www-form-urlencoded"},
      );

      _lastSent = DateTime.now();
    } catch (_) {
      // Left for the next attempt; the gate stays closed until one succeeds.
    }
  }
}
