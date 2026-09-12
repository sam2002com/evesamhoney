import 'dart:convert';

import 'package:LaQuete/client/amenity_list_screen.dart';
import 'package:LaQuete/config.dart' as config;
import 'package:LaQuete/httpclient.dart' as app_http;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Choosing a vehicle for particular days.
///
/// A list that offers a vehicle already out on those days is offering
/// something it cannot deliver, so the dates go to the server and it answers
/// with what is free. These check what the app sends and what it does with the
/// answer - the availability arithmetic itself is the server's, and is tested
/// there.

/// Records the request, so the test can assert on what was asked rather than
/// only on what was drawn.
class _Api extends app_http.HttpClient {
  final List<Map<String, dynamic>> requests = [];

  /// Registrations the server should hold back, as though already out.
  Set<String> busy = {};

  @override
  Future<String> postPage(String url, String param, Map<String, String> h) async {
    final body = jsonDecode(param.substring(4)) as Map<String, dynamic>;
    requests.add(body);

    final all = <List<dynamic>>[
      ['1', 'KAA 111A', 'Land Cruiser', '7', 'Livery', <String>[], '00x00', {}],
      ['2', 'KBB 222B', 'Minibus', '14', 'Livery', <String>[], '00x00', {}],
    ];

    final filtering = (body['travel_from']?.toString() ?? '').isNotEmpty &&
        (body['travel_to']?.toString() ?? '').isNotEmpty;
    final rows = filtering
        ? all.where((r) => !busy.contains(r[1])).toList()
        : all;

    return jsonEncode({
      'status': 'Ok',
      'data': rows,
      'filtered_by_dates': filtering ? '1' : '0',
      'unavailable_count': filtering ? busy.length.toString() : '0',
    });
  }

  @override
  Future<String> getPage(String url, Map<String, String> h) async =>
      jsonEncode({'status': 'Ok', 'data': <dynamic>[]});
}

void main() {
  late TestWidgetsFlutterBinding binding;
  late _Api api;

  setUp(() {
    binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.window.physicalSizeTestValue = const Size(1170, 2532);
    binding.window.devicePixelRatioTestValue = 3.0;
    api = _Api();
    config.Globals.httpClientOverride = api;
  });

  tearDown(() {
    config.Globals.httpClientOverride = null;
    binding.window.clearPhysicalSizeTestValue();
    binding.window.clearDevicePixelRatioTestValue();
  });

  Future<void> pump(WidgetTester tester, AmenityKind kind) async {
    await tester.pumpWidget(MaterialApp(
      home: AmenityListScreen(title: 'Vehicles', kind: kind),
    ));
    await tester.pumpAndSettle(const Duration(seconds: 2));
  }

  testWidgets('the vehicle list offers a date filter', (tester) async {
    await pump(tester, AmenityKind.vehicles);
    expect(find.text('Travel dates'), findsOneWidget);
    expect(find.text('Any dates'), findsOneWidget,
        reason: 'nothing is filtered until dates are chosen');
  });

  testWidgets('hotels and sites do not', (tester) async {
    // A hotel is not booked out by one guest and a park does not fill up, so
    // the control would be answering a question that does not arise.
    for (final kind in [AmenityKind.hotels, AmenityKind.sites]) {
      await pump(tester, kind);
      expect(find.text('Travel dates'), findsNothing,
          reason: 'no date filter belongs on $kind');
    }
  });

  testWidgets('no dates are sent until both are chosen', (tester) async {
    await pump(tester, AmenityKind.vehicles);
    expect(api.requests.length, 1);
    expect(api.requests.first.containsKey('travel_from'), isFalse);
    expect(api.requests.first.containsKey('travel_to'), isFalse);
    expect(find.text('KAA 111A'), findsOneWidget);
    expect(find.text('KBB 222B'), findsOneWidget);
  });

  testWidgets('choosing dates sends them and reloads', (tester) async {
    api.busy = {'KAA 111A'};
    await pump(tester, AmenityKind.vehicles);

    await tester.tap(find.text('Any dates'));
    await tester.pumpAndSettle();

    // The range picker opens on today; taking its default confirms a valid
    // range without depending on which day the suite happens to run.
    expect(find.byType(DateRangePickerDialog), findsOneWidget,
        reason: 'tapping the bar must open the picker');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    expect(api.requests.length, 2, reason: 'the list reloads with the dates');
    final second = api.requests.last;
    expect(second['travel_from'], isNotNull);
    expect(second['travel_to'], isNotNull);
    expect(second['travel_from'].toString(), matches(r'^\d{4}-\d{2}-\d{2}$'),
        reason: 'the server expects Y-m-d');

    // The busy vehicle is gone from the list.
    expect(find.text('KAA 111A'), findsNothing);
    expect(find.text('KBB 222B'), findsOneWidget);
  });

  testWidgets('clearing the dates asks again without them', (tester) async {
    api.busy = {'KAA 111A'};
    await pump(tester, AmenityKind.vehicles);

    await tester.tap(find.text('Any dates'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('KAA 111A'), findsNothing);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    expect(api.requests.last.containsKey('travel_from'), isFalse,
        reason: 'clearing must drop the filter, not send empty dates');
    expect(find.text('KAA 111A'), findsOneWidget);
    expect(find.text('Any dates'), findsOneWidget);
  });

  testWidgets('"none free on those dates" is said differently from "nothing here"',
      (tester) async {
    api.busy = {'KAA 111A', 'KBB 222B'};
    await pump(tester, AmenityKind.vehicles);

    // Before choosing dates, an empty list would mean there are no vehicles.
    expect(find.text('KAA 111A'), findsOneWidget);

    await tester.tap(find.text('Any dates'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    expect(find.textContaining('No vehicles are free on those dates'),
        findsOneWidget,
        reason: 'only one of these two emptinesses is solved by other dates');
  });
}
