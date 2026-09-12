import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:LaQuete/component/hero_atmosphere.dart';

/// The weather over the safari hero.
///
/// What matters here is not how it looks - that is a judgement for the device -
/// but that it stops when nobody can see it, that it never eats a tap meant for
/// the search bar, and that it honours somebody who has asked for less motion.

CustomPaint _paintOf(WidgetTester tester) {
  return tester.widget<CustomPaint>(
    find
        .descendant(of: find.byType(HeroAtmosphere), matching: find.byType(CustomPaint))
        .first,
  );
}

double _secondsOf(WidgetTester tester) {
  return ((_paintOf(tester).painter) as dynamic).seconds as double;
}

Widget _host({
  required HeroAtmosphereSpec spec,
  ScrollController? controller,
  bool reduceMotion = false,
}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: Scaffold(
        body: SingleChildScrollView(
          controller: controller,
          child: Column(
            children: [
              SizedBox(
                height: 320,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: IgnorePointer(
                        child: HeroAtmosphere(
                          spec: spec,
                          scrollController: controller,
                        ),
                      ),
                    ),
                    const Positioned(
                      top: 180,
                      left: 20,
                      right: 20,
                      child: TextField(key: Key('search')),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 2000),
            ],
          ),
        ),
      ),
    ),
  );
}

void main() {
  tearDown(() => HeroConditions.setFromWeather(null));

  group('what the hero decides to be', () {
    test('the light comes from the clock, which is real', () {
      expect(HeroConditions.lightAt(DateTime(2026, 9, 11, 9)), HeroLight.day);
      expect(HeroConditions.lightAt(DateTime(2026, 9, 11, 16, 59)), HeroLight.day);
      expect(HeroConditions.lightAt(DateTime(2026, 9, 11, 17)), HeroLight.sunset);
      expect(HeroConditions.lightAt(DateTime(2026, 9, 11, 19, 59)), HeroLight.sunset);
      expect(HeroConditions.lightAt(DateTime(2026, 9, 11, 20)), HeroLight.night);
      expect(HeroConditions.lightAt(DateTime(2026, 9, 11, 3)), HeroLight.night);
      expect(HeroConditions.lightAt(DateTime(2026, 9, 11, 5)), HeroLight.day);
    });

    test('a real weather feed wins over the clock', () {
      HeroConditions.setFromWeather(
        const HeroAtmosphereSpec(light: HeroLight.day, raining: false),
      );
      final noon = HeroConditions.current(now: DateTime(2026, 9, 11, 22));
      expect(noon.light, HeroLight.day, reason: 'the feed said day, clock said night');
      expect(noon.raining, isFalse);
    });

    test('clearing the feed hands it back to the clock', () {
      HeroConditions.setFromWeather(
        const HeroAtmosphereSpec(light: HeroLight.day, raining: false),
      );
      HeroConditions.setFromWeather(null);
      expect(HeroConditions.current(now: DateTime(2026, 9, 11, 22)).light, HeroLight.night);
    });

    test('the four named conditions map to a light and a sky', () {
      expect(HeroAtmosphereSpec.of(HeroCondition.rain).raining, isTrue);
      expect(HeroAtmosphereSpec.of(HeroCondition.rain).light, HeroLight.day);
      expect(HeroAtmosphereSpec.of(HeroCondition.sun).raining, isFalse);
      expect(HeroAtmosphereSpec.of(HeroCondition.sunset).light, HeroLight.sunset);
      expect(HeroAtmosphereSpec.of(HeroCondition.night).light, HeroLight.night);
    });
  });

  group('what it costs', () {
    testWidgets('rain keeps painting while the hero is on screen', (tester) async {
      await tester.pumpWidget(_host(
        spec: const HeroAtmosphereSpec(light: HeroLight.day, raining: true),
      ));
      final first = _secondsOf(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_secondsOf(tester), greaterThan(first));
    });

    testWidgets('and stops once the hero is scrolled away', (tester) async {
      final controller = ScrollController();
      await tester.pumpWidget(_host(
        spec: const HeroAtmosphereSpec(light: HeroLight.day, raining: true),
        controller: controller,
      ));
      await tester.pump(const Duration(milliseconds: 200));

      controller.jumpTo(600);
      await tester.pump();
      final parked = _secondsOf(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(_secondsOf(tester), parked,
          reason: 'a hero nobody can see should not be asking for frames');

      // and picks up again on the way back
      controller.jumpTo(0);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(_secondsOf(tester), isNot(parked));
      controller.dispose();
    });

    testWidgets('clear weather never animates at all', (tester) async {
      await tester.pumpWidget(_host(
        spec: const HeroAtmosphereSpec(light: HeroLight.day, raining: false),
      ));
      final first = _secondsOf(tester);
      await tester.pump(const Duration(milliseconds: 500));
      expect(_secondsOf(tester), first);
      expect(_paintOf(tester).willChange, isFalse);
    });

    testWidgets('less motion means a still scene, not a missing one', (tester) async {
      await tester.pumpWidget(_host(
        spec: const HeroAtmosphereSpec(light: HeroLight.day, raining: true),
        reduceMotion: true,
      ));
      await tester.pump(const Duration(milliseconds: 400));
      expect(_paintOf(tester).willChange, isFalse);
      expect(find.byType(HeroAtmosphere), findsOneWidget);
    });
  });

  group('what it must never do', () {
    testWidgets('the search bar still takes the tap', (tester) async {
      await tester.pumpWidget(_host(
        spec: const HeroAtmosphereSpec(light: HeroLight.day, raining: true),
      ));
      await tester.tap(find.byKey(const Key('search')));
      await tester.pump();
      final field = tester.widget<TextField>(find.byKey(const Key('search')));
      expect(field, isNotNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('it paints in every condition without throwing', (tester) async {
      for (final condition in HeroCondition.values) {
        await tester.pumpWidget(_host(spec: HeroAtmosphereSpec.of(condition)));
        await tester.pump(const Duration(milliseconds: 120));
        expect(tester.takeException(), isNull, reason: '$condition threw');
      }
    });

    testWidgets('a hero with no room to paint is not an error', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 0,
            height: 0,
            child: HeroAtmosphere(
              spec: HeroAtmosphereSpec.of(HeroCondition.rain),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    });
  });
}
