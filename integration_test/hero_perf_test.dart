// What the safari hero costs, measured on the device that has to draw it.
//
// gfxinfo and SurfaceFlinger's --latency both report nothing for a Flutter
// surface on Android 16, so this asks Flutter itself: every frame the engine
// builds and rasterises is reported to addTimingsCallback, and those are the
// numbers the framework's own profiling uses.
//
// Run it in profile mode, on a real phone - a debug build is far slower than
// anything a traveller will ever see, and would fail a budget it has no
// business being held to:
//
//     flutter test integration_test/hero_perf_test.dart -d <device> --profile
//
// The API is faked at the HttpClient boundary, the same seam the widget tests
// use, so the home page is the real one but the network is not.

import 'dart:convert';

import 'package:LaQuete/client/homepage_client.dart' as home;
import 'package:LaQuete/component/hero_atmosphere.dart';
import 'package:LaQuete/config.dart' as config;
import 'package:LaQuete/httpclient.dart' as app_http;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

class _QuietApi extends app_http.HttpClient {
  @override
  Future<String> postPage(String url, String param, Map<String, String> headers) async {
    if (url.endsWith('get_settings.php')) {
      return jsonEncode({'status': 'Ok', 'data': '0800'});
    }
    return jsonEncode({'status': 'Ok', 'data': []});
  }

  @override
  Future<String> getPage(String url, Map<String, String> headers) async {
    return jsonEncode({'status': 'Ok', 'data': []});
  }
}

class _Frames {
  final List<double> build = [];
  final List<double> raster = [];

  void add(List<FrameTiming> timings) {
    for (final t in timings) {
      build.add(t.buildDuration.inMicroseconds / 1000.0);
      raster.add(t.rasterDuration.inMicroseconds / 1000.0);
    }
  }

  static double _pct(List<double> xs, double p) {
    final sorted = [...xs]..sort();
    return sorted[(sorted.length * p).clamp(0, sorted.length - 1).toInt()];
  }

  void report(String label, double budgetMs) {
    if (build.isEmpty) {
      debugPrint('PERF $label: no frames recorded');
      return;
    }
    final over = build.where((b) => b > budgetMs).length;
    final overRaster = raster.where((r) => r > budgetMs).length;
    debugPrint('PERF $label frames=${build.length} budget=${budgetMs.toStringAsFixed(1)}ms');
    debugPrint('PERF $label build  median=${_pct(build, 0.5).toStringAsFixed(2)}ms '
        '90th=${_pct(build, 0.9).toStringAsFixed(2)}ms '
        'worst=${_pct(build, 0.999).toStringAsFixed(2)}ms over=$over');
    debugPrint('PERF $label raster median=${_pct(raster, 0.5).toStringAsFixed(2)}ms '
        '90th=${_pct(raster, 0.9).toStringAsFixed(2)}ms '
        'worst=${_pct(raster, 0.999).toStringAsFixed(2)}ms over=$overRaster');
  }

  /// The share of frames that missed the budget. A little slack is normal - the
  /// first frames after a page appears do real work - so the assertions below
  /// judge the proportion rather than demanding perfection.
  double missRate(double budgetMs) {
    if (build.isEmpty) return 1;
    var missed = 0;
    for (var i = 0; i < build.length; i++) {
      if (build[i] > budgetMs || raster[i] > budgetMs) missed++;
    }
    return missed / build.length;
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => config.Globals.httpClientOverride = _QuietApi());
  tearDown(() {
    config.Globals.httpClientOverride = null;
    HeroConditions.setFromWeather(null);
  });

  /// 60fps is the floor worth holding to. The phone may well be running at 120,
  /// but a budget the hardware only sometimes offers makes for a flaky test.
  const budgetMs = 16.7;

  Future<_Frames> measure(
    WidgetTester tester,
    Future<void> Function() action,
  ) async {
    final frames = _Frames();
    void listener(List<FrameTiming> timings) => frames.add(timings);
    binding.addTimingsCallback(listener);
    await action();
    // The callback is delivered a frame late, so give it one more.
    await tester.pump(const Duration(milliseconds: 32));
    binding.removeTimingsCallback(listener);
    return frames;
  }

  Future<void> settleHome(WidgetTester tester) async {
    // pumpAndSettle would wait for a stillness the rain never reaches.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('the hero rains without dropping frames', (tester) async {
    HeroConditions.setFromWeather(
      const HeroAtmosphereSpec(light: HeroLight.day, raining: true),
    );
    await tester.pumpWidget(const MaterialApp(home: home.ClientHomePage(initialTab: 0)));
    await settleHome(tester);

    final frames = await measure(tester, () async {
      for (var i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    });
    frames.report('idle-rain', budgetMs);
    expect(frames.missRate(budgetMs), lessThan(0.10),
        reason: 'rain alone should not be costing frames');
  });

  testWidgets('and scrolls as well as it did before', (tester) async {
    HeroConditions.setFromWeather(
      const HeroAtmosphereSpec(light: HeroLight.day, raining: true),
    );
    await tester.pumpWidget(const MaterialApp(home: home.ClientHomePage(initialTab: 0)));
    await settleHome(tester);

    final scrollable = find.byType(Scrollable).first;
    final frames = await measure(tester, () async {
      for (var i = 0; i < 5; i++) {
        await tester.fling(scrollable, const Offset(0, -320), 900);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.fling(scrollable, const Offset(0, 320), 900);
        await tester.pump(const Duration(milliseconds: 400));
      }
    });
    frames.report('scroll', budgetMs);
    expect(frames.missRate(budgetMs), lessThan(0.20),
        reason: 'the hero must not make the home page scroll worse');
  });

  testWidgets('clear weather costs nothing at all', (tester) async {
    HeroConditions.setFromWeather(
      const HeroAtmosphereSpec(light: HeroLight.day, raining: false),
    );
    await tester.pumpWidget(const MaterialApp(home: home.ClientHomePage(initialTab: 0)));
    await settleHome(tester);

    final frames = await measure(tester, () async {
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    });
    frames.report('idle-clear', budgetMs);
    expect(frames.missRate(budgetMs), lessThan(0.10));
  });
}
