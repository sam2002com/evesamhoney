import 'dart:convert';

import 'package:LaQuete/client/amenity_booking_screen.dart';
import 'package:LaQuete/client/amenity_list_screen.dart';
import 'package:LaQuete/config.dart' as config;
import 'package:LaQuete/httpclient.dart' as app_http;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The seat plan on the screen the request names: vehicle booking.
///
/// It reaches this screen as a constructor argument rather than a fetch - the
/// detail page already has the string, and asking the server again for
/// something it has just sent would be a round trip for nothing.
void main() {
  const plan = "00xx3\r\n00x00\r\nxxx00\r\n00x00";

  late TestWidgetsFlutterBinding binding;

  setUp(() {
    binding = TestWidgetsFlutterBinding.ensureInitialized();
    // Wider than a phone on purpose. flutter_test draws every glyph as a
    // full-width square, so the date tiles on this screen - an icon plus a
    // formatted date in a half-width box - overflow by a few pixels on a
    // phone-width viewport. That overflow is the test font, not the layout:
    // it reproduces with the seat plan removed entirely. Nothing below asserts
    // anything about geometry.
    binding.window.physicalSizeTestValue = const Size(2400, 2400);
    binding.window.devicePixelRatioTestValue = 2.0;
  });

  tearDown(() {
    config.Globals.httpClientOverride = null;
    binding.window.clearPhysicalSizeTestValue();
    binding.window.clearDevicePixelRatioTestValue();
  });

  Future<void> pump(WidgetTester tester,
      {required AmenityKind kind, String seating = ""}) async {
    // The screen loads charges on open; an empty answer is enough, because
    // nothing below depends on pricing.
    config.Globals.httpClientOverride = _Quiet();
    await tester.pumpWidget(MaterialApp(
      home: AmenityBookingScreen(
        entityId: '7',
        entityName: 'KDA 001X',
        kind: kind,
        seating: seating,
      ),
    ));
    await tester.pumpAndSettle(const Duration(seconds: 2));
  }

  Future<void> scrollTo(WidgetTester tester, Finder target) async {
    final list = find.byType(Scrollable).first;
    for (var i = 0; i < 14 && target.evaluate().isEmpty; i++) {
      await tester.drag(list, const Offset(0, -300));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('a vehicle booking shows the seat plan', (tester) async {
    await pump(tester, kind: AmenityKind.vehicles, seating: plan);
    await scrollTo(tester, find.text('Front of vehicle'));

    expect(find.text('Seat plan'), findsOneWidget);
    expect(find.text('Front of vehicle'), findsOneWidget);
    expect(find.text('Driver'), findsOneWidget);
    // 00xx3 -> 2, 00x00 -> 4, xxx00 -> 2, 00x00 -> 4.
    expect(find.text('12 seats'), findsOneWidget);
    expect(find.textContaining('00xx3'), findsNothing,
        reason: 'the stored string must never be shown raw');
  });

  testWidgets('a vehicle with no plan on file shows no empty frame',
      (tester) async {
    await pump(tester, kind: AmenityKind.vehicles, seating: "");
    await scrollTo(tester, find.text('Seat plan'));
    expect(find.text('Seat plan'), findsNothing);
  });

  testWidgets('a hotel booking never shows one', (tester) async {
    await pump(tester, kind: AmenityKind.hotels, seating: plan);
    await scrollTo(tester, find.text('Seat plan'));
    expect(find.text('Seat plan'), findsNothing,
        reason: 'a seat plan on a hotel would be nonsense');
  });
}

class _Quiet extends app_http.HttpClient {
  @override
  Future<String> postPage(String url, String param, Map<String, String> h) async =>
      jsonEncode({'status': 'Ok', 'data': <dynamic>[]});

  @override
  Future<String> getPage(String url, Map<String, String> h) async =>
      jsonEncode({'status': 'Ok', 'data': <dynamic>[]});
}
