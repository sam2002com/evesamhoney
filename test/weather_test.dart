import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:LaQuete/component/hero_atmosphere.dart';
import 'package:LaQuete/config.dart' as config;
import 'package:LaQuete/httpclient.dart' as app_http;
import 'package:LaQuete/weather.dart';

/// The weather service.
///
/// Two things matter here. It has to read Open-Meteo correctly - rain is rain,
/// night is night, and the gold only comes out near sunset. And it has to fail
/// quietly: a refused location or a dead network leaves the hero exactly as it
/// was, because nobody should see an error about the sky.

class _Sky extends app_http.HttpClient {
  String body;
  int calls = 0;
  String lastUrl = '';

  _Sky(this.body);

  @override
  Future<String> getPage(String url, Map<String, String> headers) async {
    calls += 1;
    lastUrl = url;
    return body;
  }

  @override
  Future<String> postPage(String url, String param, Map<String, String> headers) async {
    return body;
  }
}

String reply({
  required int code,
  int isDay = 1,
  String now = '2026-09-11T12:00',
  String sunset = '2026-09-11T18:34',
}) {
  return jsonEncode({
    'current': {'time': now, 'weather_code': code, 'is_day': isDay},
    'daily': {
      'time': ['2026-09-11'],
      'sunrise': ['2026-09-11T06:21'],
      'sunset': [sunset],
    },
  });
}

void main() {
  late _Sky sky;

  setUp(() {
    sky = _Sky(reply(code: 0));
    config.Globals.httpClientOverride = sky;
    WeatherService.positionOverride = () async => (lat: -1.29, lng: 36.82);
    WeatherService.instance.forget();
    HeroConditions.setFromWeather(null);
  });

  tearDown(() {
    config.Globals.httpClientOverride = null;
    WeatherService.positionOverride = null;
    WeatherService.clockOverride = null;
    WeatherService.instance.forget();
    HeroConditions.setFromWeather(null);
  });

  group('what is falling out of the sky', () {
    test('drizzle, rain, showers and storms are all wet', () {
      for (final code in [51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82, 95, 96, 99]) {
        expect(WeatherService.isWet(code), isTrue, reason: 'code $code should be wet');
      }
    });

    test('clear, cloud and fog are not', () {
      for (final code in [0, 1, 2, 3, 45, 48]) {
        expect(WeatherService.isWet(code), isFalse, reason: 'code $code should be dry');
      }
    });

    test('a clear sky asks the hero for no rain', () async {
      sky.body = reply(code: 0);
      final spec = await WeatherService.instance.refresh();
      expect(spec!.raining, isFalse);
      expect(spec.light, HeroLight.day);
    });

    test('rain asks for rain', () async {
      sky.body = reply(code: 63);
      final spec = await WeatherService.instance.refresh();
      expect(spec!.raining, isTrue);
    });

    test('and the hero is told without anybody asking it twice', () async {
      sky.body = reply(code: 61);
      await WeatherService.instance.refresh();
      expect(HeroConditions.current().raining, isTrue);
      expect(WeatherService.instance.last!.describe, 'rain');
    });
  });

  group('the light', () {
    test('night is whatever the service says night is', () async {
      sky.body = reply(code: 0, isDay: 0, now: '2026-09-11T20:10');
      final spec = await WeatherService.instance.refresh();
      expect(spec!.light, HeroLight.night);
    });

    test('the hour before sunset goes gold', () async {
      sky.body = reply(code: 0, now: '2026-09-11T17:40', sunset: '2026-09-11T18:34');
      final spec = await WeatherService.instance.refresh();
      expect(spec!.light, HeroLight.sunset);
    });

    test('the middle of the afternoon does not', () async {
      sky.body = reply(code: 0, now: '2026-09-11T14:00', sunset: '2026-09-11T18:34');
      final spec = await WeatherService.instance.refresh();
      expect(spec!.light, HeroLight.day);
    });

    test('and rain at dusk is still dusk', () async {
      sky.body = reply(code: 65, now: '2026-09-11T18:00', sunset: '2026-09-11T18:34');
      final spec = await WeatherService.instance.refresh();
      expect(spec!.light, HeroLight.sunset);
      expect(spec.raining, isTrue);
    });

    test('a reply with no sunset in it still works out day from night', () async {
      sky.body = jsonEncode({
        'current': {'time': '2026-09-11T12:00', 'weather_code': 0, 'is_day': 1},
      });
      final spec = await WeatherService.instance.refresh();
      expect(spec!.light, HeroLight.day);
    });
  });

  group('how often it asks', () {
    test('a fresh reading is reused rather than refetched', () async {
      await WeatherService.instance.refresh();
      await WeatherService.instance.refresh();
      expect(sky.calls, 1);
    });

    test('a stale one is fetched again', () async {
      var now = DateTime(2026, 9, 11, 12);
      WeatherService.clockOverride = () => now;
      await WeatherService.instance.refresh();
      now = now.add(WeatherService.freshFor + const Duration(minutes: 1));
      await WeatherService.instance.refresh();
      expect(sky.calls, 2);
    });

    test('and a pull to refresh always asks', () async {
      await WeatherService.instance.refresh();
      await WeatherService.instance.refresh(force: true);
      expect(sky.calls, 2);
    });
  });

  group('when there is no answer', () {
    Future<void> expectsQuietFailure(String body, String why) async {
      sky.body = body;
      final spec = await WeatherService.instance.refresh(force: true);
      expect(spec, isNull, reason: why);
      expect(HeroConditions.current().raining, HeroConditions.rainByDefault,
          reason: 'the hero should be left on the clock');
    }

    test('a dead network', () async {
      await expectsQuietFailure(
        '{"res":"network","status":"System Error","statusCode":"0","statusMessage":"Connection error","data":""}',
        'the app client answers this way instead of throwing',
      );
    });

    test('an empty body', () => expectsQuietFailure('', 'nothing to read'));
    test('something that is not json', () => expectsQuietFailure('<html>502</html>', 'a proxy page'));
    test('json of the wrong shape', () => expectsQuietFailure('[1,2,3]', 'a list, not an object'));
    test('no current block', () => expectsQuietFailure('{"daily":{}}', 'half a reply'));
    test('no weather code', () async {
      await expectsQuietFailure('{"current":{"time":"2026-09-11T12:00"}}', 'the one field that matters');
    });

    test('a good reading already held is not thrown away by a bad one', () async {
      sky.body = reply(code: 61);
      await WeatherService.instance.refresh();
      expect(HeroConditions.current().raining, isTrue);

      sky.body = 'not json at all';
      final spec = await WeatherService.instance.refresh(force: true);
      expect(spec, isNull);
      expect(HeroConditions.current().raining, isTrue,
          reason: 'yesterday\'s answer beats no answer');
    });
  });

  group('where it looks', () {
    test('the device fix when there is one', () async {
      WeatherService.positionOverride = () async => (lat: -2.5, lng: 37.5);
      await WeatherService.instance.refresh(force: true);
      expect(sky.lastUrl, contains('latitude=-2.500'));
      expect(sky.lastUrl, contains('longitude=37.500'));
    });

    test('and the fallback when the phone will not say', () async {
      WeatherService.positionOverride = () async => null;
      await WeatherService.instance.refresh(force: true);
      expect(sky.lastUrl,
          contains('latitude=${WeatherService.fallbackPoint.lat.toStringAsFixed(3)}'));
    });

    test('it asks for exactly what the hero needs and no more', () async {
      await WeatherService.instance.refresh(force: true);
      expect(sky.lastUrl, contains('current=weather_code%2Cis_day'));
      expect(sky.lastUrl, contains('daily=sunrise%2Csunset'));
      expect(sky.lastUrl, contains('forecast_days=1'));
    });
  });
}
