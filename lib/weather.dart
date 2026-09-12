import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import 'component/hero_atmosphere.dart';
import 'config.dart';
import 'httpclient.dart';
import 'log.dart';

/// Real weather for the safari hero.
///
/// The hero could already be told what to show; until now nothing was telling
/// it, so it fell back to the device clock and decorative rain. This is the
/// thing that tells it.
///
/// Open-Meteo is the source: no key, no account, no quota to run out in the
/// middle of a safari season, and it answers with the two things the hero
/// actually needs - what the sky is doing, and when the sun goes down here.
///
/// Nothing in here is allowed to matter. A refused location, a dead network, a
/// reply in a shape we did not expect: all of them return null, the hero keeps
/// the light of the clock, and nobody sees an error about the weather.

@immutable
class WeatherReading {
  /// The WMO code the service reported, kept so a log line can say why the
  /// hero looks the way it does.
  final int code;
  final HeroAtmosphereSpec spec;
  final DateTime at;

  const WeatherReading({required this.code, required this.spec, required this.at});

  String get describe {
    if (code >= 95) return 'thunderstorm';
    if (code >= 80) return 'showers';
    if (code >= 71 && code <= 77) return 'snow';
    if (code >= 61) return 'rain';
    if (code >= 51) return 'drizzle';
    if (code == 45 || code == 48) return 'fog';
    if (code >= 1 && code <= 3) return 'cloud';
    return 'clear';
  }
}

typedef WeatherPoint = ({double lat, double lng});

class WeatherService {
  WeatherService._();

  static final WeatherService instance = WeatherService._();

  /// Weather does not turn on a sixpence, and the hero is scenery. Twenty
  /// minutes is often enough to catch a squall and rare enough to cost nothing.
  static const Duration freshFor = Duration(minutes: 20);

  /// How long before sunset the light starts to go gold.
  static const Duration goldenHour = Duration(minutes: 75);

  /// Where to look when the phone will not say where it is.
  ///
  /// Most travellers have not granted location on the home screen and this
  /// asks nobody to, so without a fallback the feature would almost never run.
  /// Nairobi is the operating centre - close enough for a sky, and real
  /// weather rather than invented weather. Anything read from the device wins
  /// over it.
  static const WeatherPoint fallbackPoint = (lat: -1.2921, lng: 36.8219);

  /// Test seams. Neither is used in a running app.
  @visibleForTesting
  static Future<WeatherPoint?> Function()? positionOverride;
  @visibleForTesting
  static DateTime Function()? clockOverride;

  WeatherReading? _last;

  WeatherReading? get last => _last;

  @visibleForTesting
  void forget() {
    _last = null;
  }

  bool get _stale {
    final at = _last?.at;
    if (at == null) return true;
    return (clockOverride?.call() ?? DateTime.now()).difference(at) > freshFor;
  }

  /// Asks the sky what it is doing, and hands the answer to the hero.
  ///
  /// Returns null when there is no answer to be had, which leaves whatever the
  /// hero was already showing alone.
  Future<HeroAtmosphereSpec?> refresh({bool force = false}) async {
    if (!force && !_stale) return _last?.spec;

    try {
      final point = await _where();
      final body = await _fetch(point);
      if (body == null) return null;

      final reading = _read(body);
      if (reading == null) return null;

      _last = reading;
      HeroConditions.setFromWeather(reading.spec);
      appLog('weather: ${reading.describe} (wmo ${reading.code}) -> '
          '${reading.spec.light.name}${reading.spec.raining ? ", raining" : ""}');
      return reading.spec;
    } catch (e) {
      // The weather is decoration. It never gets to break a home page.
      appLog('weather unavailable: $e');
      return null;
    }
  }

  /// The device's own fix if it already has one, otherwise the fallback.
  ///
  /// Deliberately never prompts: the home page is not the place to ask for
  /// location, and the app already asks where the answer actually matters.
  Future<WeatherPoint> _where() async {
    final override = positionOverride;
    if (override != null) return (await override()) ?? fallbackPoint;

    try {
      final permission = await Geolocator.checkPermission();
      final granted = permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;
      if (granted) {
        final fix = await Geolocator.getLastKnownPosition();
        if (fix != null) return (lat: fix.latitude, lng: fix.longitude);
      }
    } catch (_) {
      // No permission, no location services, no fix. The fallback stands.
    }
    return fallbackPoint;
  }

  Future<String?> _fetch(WeatherPoint point) async {
    final url = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': point.lat.toStringAsFixed(3),
      'longitude': point.lng.toStringAsFixed(3),
      'current': 'weather_code,is_day',
      'daily': 'sunrise,sunset',
      'forecast_days': '1',
      'timezone': 'auto',
    }).toString();

    final client = Globals.httpClientOverride ?? HttpClient();
    final body = await client.getPage(url, const {'Accept': 'application/json'});
    if (body.isEmpty) return null;
    // The app's client answers a dead network with its own envelope rather
    // than throwing, so that shape has to be recognised and refused.
    if (body.contains('"statusMessage":"Connection error"')) return null;
    return body;
  }

  /// Turns Open-Meteo's reply into a sky.
  WeatherReading? _read(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map) return null;

    final current = decoded['current'];
    if (current is! Map) return null;

    final code = _asInt(current['weather_code']);
    if (code == null) return null;
    final isDay = _asInt(current['is_day']) ?? 1;

    final now = _asTime(current['time']) ?? (clockOverride?.call() ?? DateTime.now());
    final sunset = _asTime(_firstOf(decoded['daily'], 'sunset'));

    return WeatherReading(
      code: code,
      at: clockOverride?.call() ?? DateTime.now(),
      spec: HeroAtmosphereSpec(
        light: _lightFrom(isDay: isDay, now: now, sunset: sunset),
        raining: isWet(code),
      ),
    );
  }

  /// Night comes from the service, which knows where the sun actually is at
  /// this latitude. The gold before it is worked out from the sunset it gives.
  HeroLight _lightFrom({required int isDay, required DateTime now, DateTime? sunset}) {
    if (isDay == 0) return HeroLight.night;
    if (sunset != null && !now.isAfter(sunset) && sunset.difference(now) <= goldenHour) {
      return HeroLight.sunset;
    }
    return HeroLight.day;
  }

  /// WMO weather codes that mean something is falling out of the sky.
  ///
  /// Drizzle and freezing drizzle (51-57), rain and freezing rain (61-67),
  /// snow (71-77), showers (80-86) and thunderstorms (95-99). Fog is not rain,
  /// however much it looks like it from indoors.
  static bool isWet(int code) {
    if (code >= 51 && code <= 67) return true;
    if (code >= 71 && code <= 77) return true;
    if (code >= 80 && code <= 86) return true;
    if (code >= 95 && code <= 99) return true;
    return false;
  }

  static int? _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static DateTime? _asTime(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value);
  }

  static Object? _firstOf(Object? daily, String key) {
    if (daily is! Map) return null;
    final list = daily[key];
    if (list is List && list.isNotEmpty) return list.first;
    return null;
  }
}
