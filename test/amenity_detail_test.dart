import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:LaQuete/client/amenity_detail_screen.dart';
import 'package:LaQuete/client/amenity_list_screen.dart';
import 'package:LaQuete/config.dart' as config;
import 'package:LaQuete/httpclient.dart' as app_http;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tapping an amenity opens its own page. It used to unfold the card in place.
///
/// The three kinds share one card and one detail page, so each test below runs
/// against all three - that is what "replicated to the other amenities" has to
/// mean if it is to stay true.

class _Api extends app_http.HttpClient {
  final AmenityKind kind;
  _Api(this.kind);

  @override
  Future<String> postPage(String url, String param, Map<String, String> h) async {
    if (kind == AmenityKind.vehicles) {
      // 0 id, 1 regno, 2 type, 3 capacity, 4 branding, 5 images[]
      return jsonEncode({
        'status': 'Ok',
        'data': [
          // Index 6 is the seat plan, exactly as production stores it - CRLF
          // and all. Index 7 is what each seat is doing: seat 1 is on the road,
          // seats 2 and 3 are held by a confirmed booking, the rest are free.
          ['7', 'KDA 001X', 'Land Cruiser', '7', 'Company livery',
           ['/one.jpg', '/two.jpg', '/three.jpg'],
           '00xx3\r\n00x00\r\nxxx00\r\n00x00',
           {'1': 'occupied', '2': 'booked', '3': 'booked'}],
        ],
      });
    }
    // 0 id, 1 name, 2 county, 3 location, 4 details, 5 website,
    // 6 type, 7 latlng, 8 images[], 9 activities[]
    return jsonEncode({
      'status': 'Ok',
      'data': [
        ['3', 'Amboseli Serena', 'Kajiado', 'Amboseli',
         'A lodge under Kilimanjaro.', 'www.example.test',
         'Lodge', '', ['/one.jpg', '/two.jpg', '/three.jpg'],
         ['Game drive', 'Bird watching']],
      ],
    });
  }

  @override
  Future<String> getPage(String url, Map<String, String> h) async =>
      jsonEncode({'status': 'Ok', 'data': <dynamic>[]});
}

const kinds = <AmenityKind, String>{
  AmenityKind.hotels: 'Hotels',
  AmenityKind.sites: 'Sites',
  AmenityKind.vehicles: 'Vehicles',
};

/// The detail page is a lazily-built ListView, so a section far enough down is
/// not in the tree until it is scrolled to. Dragging until it appears asserts
/// the same thing as reading it on a phone.
Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 12 && target.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await tester.pumpAndSettle();
  }
}

/// Opens the first amenity in the list.
///
/// Named rather than "the first InkWell": the vehicle list grew a date filter
/// above the cards, which is also an InkWell, and a test that taps by position
/// silently started opening the date picker instead of the amenity.
Future<void> _openFirstCard(WidgetTester tester) async {
  await tester.tap(find.byType(Card).first);
  await tester.pumpAndSettle(const Duration(seconds: 2));
}

Future<void> _pumpList(WidgetTester tester, AmenityKind kind) async {
  config.Globals.httpClientOverride = _Api(kind);
  await tester.pumpWidget(MaterialApp(
    home: AmenityListScreen(title: kinds[kind]!, kind: kind),
  ));
  await tester.pumpAndSettle(const Duration(seconds: 2));
}

/// A 1x1 transparent PNG, and an HttpClient that answers every request with it.
///
/// The widget-test harness fails every real network call with a 400, so
/// Image.network throws while resolving and the exception fails the test - even
/// though the app handles it through errorBuilder. Serving real bytes lets the
/// gallery be tested for what it does rather than for what the harness allows.
final Uint8List _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
    'YPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

class _ImageOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _FakeHttpClient();
}

class _FakeHttpClient implements HttpClient {
  @override
  bool autoUncompress = true;
  @override
  Duration? connectionTimeout;
  @override
  Duration idleTimeout = const Duration(seconds: 15);
  @override
  int? maxConnectionsPerHost;
  @override
  String? userAgent;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _FakeRequest();

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRequest implements HttpClientRequest {
  @override
  final HttpHeaders headers = _FakeHeaders();

  @override
  Future<HttpClientResponse> close() async => _FakeResponse();

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHeaders implements HttpHeaders {
  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeResponse implements HttpClientResponse {
  @override
  int get statusCode => HttpStatus.ok;
  @override
  int get contentLength => _png.length;
  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;
  @override
  HttpHeaders get headers => _FakeHeaders();

  @override
  StreamSubscription<List<int>> listen(void Function(List<int>)? onData,
      {Function? onError, void Function()? onDone, bool? cancelOnError}) {
    return Stream<List<int>>.fromIterable([_png]).listen(onData,
        onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  }

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late TestWidgetsFlutterBinding binding;

  setUpAll(() => HttpOverrides.global = _ImageOverrides());
  tearDownAll(() => HttpOverrides.global = null);

  setUp(() {
    binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.window.physicalSizeTestValue = const Size(1170, 2532);
    binding.window.devicePixelRatioTestValue = 3.0;
  });

  tearDown(() {
    config.Globals.httpClientOverride = null;
    binding.window.clearPhysicalSizeTestValue();
    binding.window.clearDevicePixelRatioTestValue();
  });

  for (final entry in kinds.entries) {
    final kind = entry.key;
    final label = entry.value;

    testWidgets('$label: the card no longer expands', (tester) async {
      await _pumpList(tester, kind);
      expect(find.byType(ExpansionTile), findsNothing,
          reason: 'the list must not unfold records in place any more');
    });

    testWidgets('$label: tapping a card opens the detail page', (tester) async {
      await _pumpList(tester, kind);

      expect(find.byType(AmenityDetailScreen), findsNothing,
          reason: 'nothing is open before the tap');

      await _openFirstCard(tester);

      expect(find.byType(AmenityDetailScreen), findsOneWidget,
          reason: 'the tap must navigate, not expand');
      expect(find.byType(AmenityListScreen), findsNothing,
          reason: 'the detail page replaces the list on screen');
    });

    testWidgets('$label: the detail page carries the record', (tester) async {
      await _pumpList(tester, kind);
      await _openFirstCard(tester);

      final expectedName =
          kind == AmenityKind.vehicles ? 'KDA 001X' : 'Amboseli Serena';
      final expectedBody = kind == AmenityKind.vehicles
          ? 'Company livery'
          : 'A lodge under Kilimanjaro.';

      expect(find.text(expectedName), findsWidgets);
      // On a vehicle the seat plan now sits above the description, so the
      // description can start below the fold.
      await _scrollTo(tester, find.textContaining(expectedBody));
      expect(find.textContaining(expectedBody), findsWidgets,
          reason: 'the description was the point of expanding the card');
    });

    testWidgets('$label: every photo is reachable, not just the first',
        (tester) async {
      await _pumpList(tester, kind);
      await _openFirstCard(tester);

      // Three images were sent. The card showed one thumbnail; the page has to
      // offer all of them, which is what the pager and its counter are for.
      expect(find.byType(PageView), findsOneWidget);
      expect(find.text('1/3'), findsOneWidget,
          reason: 'the counter must show how many photos there are');
    });

    testWidgets('$label: the website shows only where there is one',
        (tester) async {
      await _pumpList(tester, kind);
      await _openFirstCard(tester);
      // Scrolls to the end either way, so a negative result means "nowhere on
      // the page" rather than "not on the first screenful".
      await _scrollTo(tester, find.text('www.example.test'));

      if (kind == AmenityKind.vehicles) {
        expect(find.text('www.example.test'), findsNothing,
            reason: 'vehicles have no website field');
      } else {
        expect(find.text('www.example.test'), findsOneWidget,
            reason: 'the API sends it and the card had nowhere to put it');
      }
    });

    testWidgets('$label: Book is on the detail page, not in the list',
        (tester) async {
      await _pumpList(tester, kind);
      // Matched on the label, not the widget type: ElevatedButton.icon returns
      // a private subclass, and find.byType matches exact runtime types, so a
      // byType assertion here would pass whether the button existed or not.
      expect(find.text('Book'), findsNothing,
          reason: 'booking is decided after reading, not from the list');

      await _openFirstCard(tester);
      expect(find.text('Book'), findsOneWidget);
    });
  }

  testWidgets('a vehicle shows its seat plan; a hotel has none', (tester) async {
    await _pumpList(tester, AmenityKind.vehicles);
    await _openFirstCard(tester);
    await _scrollTo(tester, find.text('Front of vehicle'));

    expect(find.text('Seat plan'), findsOneWidget);
    expect(find.text('Front of vehicle'), findsOneWidget,
        reason: 'the plan is drawn, not printed as the raw string');
    // 00xx3 -> 2, 00x00 -> 4, xxx00 -> 2, 00x00 -> 4.
    expect(find.text('12 seats · Capacity 7 seats'), findsOneWidget);
    expect(find.text('Driver'), findsOneWidget);
    // The raw plan must never reach the screen.
    expect(find.textContaining('00xx3'), findsNothing);
  });

  testWidgets('seats show the state the server reports', (tester) async {
    await _pumpList(tester, AmenityKind.vehicles);
    await _openFirstCard(tester);
    await _scrollTo(tester, find.text('Front of vehicle'));

    final assets = tester
        .widgetList<Image>(find.byType(Image))
        .whereType<Image>()
        .map((i) => i.image)
        .whereType<AssetImage>()
        .map((a) => a.assetName)
        .toList();

    // Twelve seats: one occupied, two booked, nine free - plus one legend
    // swatch for each of the three states on screen.
    expect(assets.where((a) => a.contains('seat_occupied')).length, 1 + 1);
    expect(assets.where((a) => a.contains('seat_booked')).length, 2 + 1);
    expect(assets.where((a) => a.contains('seat_empty')).length, 9 + 1);

    // And the key names them.
    expect(find.text('Occupied'), findsOneWidget);
    expect(find.text('Booked'), findsOneWidget);
    expect(find.text('Available'), findsOneWidget);
    expect(find.text('Reserved'), findsNothing,
        reason: 'nothing reserved any seats, so the key must not offer it');
  });

  testWidgets('a hotel has no seat plan section', (tester) async {
    await _pumpList(tester, AmenityKind.hotels);
    await _openFirstCard(tester);
    await _scrollTo(tester, find.text('Seat plan'));
    expect(find.text('Seat plan'), findsNothing);
  });

  testWidgets('an older API that sends no seat plan is handled',
      (tester) async {
    // A device on a new build talking to a server that has not been updated
    // gets a six-element row and must simply show no plan.
    config.Globals.httpClientOverride = _OldApi();
    await tester.pumpWidget(const MaterialApp(
      home: AmenityListScreen(title: 'Vehicles', kind: AmenityKind.vehicles),
    ));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    await _openFirstCard(tester);

    expect(tester.takeException(), isNull,
        reason: 'a missing index must not crash the page');
    expect(find.text('Seat plan'), findsNothing);
  });

  testWidgets('activities are listed on the detail page', (tester) async {
    await _pumpList(tester, AmenityKind.hotels);
    await _openFirstCard(tester);
    await _scrollTo(tester, find.text('Game drive'));
    expect(find.text('Game drive'), findsOneWidget);
    expect(find.text('Bird watching'), findsOneWidget);
  });

  testWidgets('an amenity with nothing written about it still opens',
      (tester) async {
    // Empty description, no activities, no photos - the case that used to
    // render an expanded card saying only "no further details".
    config.Globals.httpClientOverride = _Empty();
    await tester.pumpWidget(const MaterialApp(
      home: AmenityListScreen(title: 'Hotels', kind: AmenityKind.hotels),
    ));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    await _openFirstCard(tester);

    expect(find.byType(AmenityDetailScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(find.text('Book'), findsOneWidget,
        reason: 'a sparse record must still be bookable');
  });
}

/// The vehicles payload as it looked before the seat plan was appended.
class _OldApi extends app_http.HttpClient {
  @override
  Future<String> postPage(String url, String param, Map<String, String> h) async =>
      jsonEncode({
        'status': 'Ok',
        'data': [
          ['7', 'KDA 001X', 'Land Cruiser', '7', 'Company livery', <String>[]],
        ],
      });

  @override
  Future<String> getPage(String url, Map<String, String> h) async =>
      jsonEncode({'status': 'Ok', 'data': <dynamic>[]});
}

class _Empty extends app_http.HttpClient {
  @override
  Future<String> postPage(String url, String param, Map<String, String> h) async =>
      jsonEncode({
        'status': 'Ok',
        'data': [
          ['9', 'Bare Lodge', '', '', '', '', '', '', <String>[], <String>[]],
        ],
      });

  @override
  Future<String> getPage(String url, Map<String, String> h) async =>
      jsonEncode({'status': 'Ok', 'data': <dynamic>[]});
}
