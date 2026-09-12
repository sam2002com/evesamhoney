import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../config.dart';

/// Vehicle tracking that keeps running with the app closed.
///
/// Backed by an Android foreground service, because that is the only way the
/// system will give an app location in the background. The guide sees a
/// permanent notification while it runs — that is Android's requirement and
/// also the right thing: somebody being tracked should be able to see that
/// they are.
///
/// The rule is simple and lives in one place: it runs while the guide has a
/// booking at status 3, and not otherwise.
class VehicleTracking {
  static const MethodChannel _channel = MethodChannel('laquete/tracking');

  static bool _running = false;
  static bool get isRunning => _running;

  /// Whether the guide has granted location *always*, which is what background
  /// reporting needs. Foreground-only permission is not enough.
  static Future<bool> hasBackgroundPermission() async {
    try {
      final permission = await Geolocator.checkPermission();
      return permission == LocationPermission.always;
    } catch (_) {
      return false;
    }
  }

  /// Asks for what is needed, in the order Android insists on.
  ///
  /// Foreground first; only then can background be requested, and on Android 11
  /// and above the system refuses to show a dialog for it at all — it has to be
  /// granted from the settings screen. So this returns false and the caller
  /// sends the guide there rather than silently failing.
  static Future<bool> requestPermission() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return false;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return false;
      }
      if (permission == LocationPermission.always) return true;

      // whileInUse. Asking again is what escalates it on some versions; where
      // it does not, the caller opens settings.
      permission = await Geolocator.requestPermission();
      return permission == LocationPermission.always;
    } catch (_) {
      return false;
    }
  }

  /// Opens the app's settings page, where "Allow all the time" lives.
  static Future<void> openSettings() async {
    try {
      await Geolocator.openAppSettings();
    } catch (_) {
      // Nothing else to try.
    }
  }

  /// Starts reporting. Safe to call repeatedly — the service is a singleton and
  /// a second start just refreshes the credentials it posts with.
  static Future<void> start() async {
    try {
      // Android 13 and up will not show the service's notification without
      // this, and a foreground service whose notification is hidden looks
      // exactly like one that never started - which is how this was missed.
      if (await Permission.notification.isDenied) {
        await Permission.notification.request();
      }
      await _channel.invokeMethod('start', {
        'server': Globals.server,
        'deviceid': Globals.deviceid,
      });
      _running = true;
    } catch (_) {
      _running = false;
    }
  }

  static Future<void> stop() async {
    try {
      await _channel.invokeMethod('stop');
    } catch (_) {
      // Either it was not running or the platform is not Android.
    }
    _running = false;
  }
}
