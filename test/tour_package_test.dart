import 'dart:convert';

import 'package:LaQuete/client/tour_package.dart';
import 'package:LaQuete/client/tour_package_reservation.dart' as reservation;
import 'package:LaQuete/config.dart' as config;
import 'package:LaQuete/httpclient.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A destination row shaped exactly as appi/get_tourism.php's
/// load_package_details sends one - 28 fields, the last (site_details) a
/// nested list of 10 (site) or 11 (hotel) fields.
List<dynamic> _destinationRow({
  required String type,
  required List<dynamic> siteDetails,
  List<dynamic> activities = const [],
}) {
  return [
    "1",
    "46",
    "1",
    "Day description",
    "Itinerary text",
    "start",
    "",
    "",
    "",
    "",
    type,
    "Somewhere",
    "",
    "10",
    "Personal means",
    "",
    "",
    "08:00 AM",
    "09:00 AM",
    "09:00 AM",
    "05:00 PM",
    activities,
    "",
    "0",
    [],
    siteDetails,
  ];
}

final _siteDetails = [
  "10",
  "A site",
  "Nairobi",
  "0700000000",
  "Site details",
  ["-1.28", "36.82"],
  [],
  "https://example.com",
  "Nairobi",
  "Game park",
];

final _hotelDetails = [
  "11",
  "A hotel",
  "Nairobi",
  "0700000001",
  "Hotel details",
  ["-1.29", "36.83"],
  [],
  "https://example.com",
  "Nairobi",
  "Lodge",
  "3 star",
];

Map<String, dynamic> _charges() => {
      "resident": [
        {
          "age_group": "adult",
          "charges": [
            {"currency": "KES", "amount": "1000"}
          ],
        },
      ],
      "nonresident": [
        {
          "age_group": "adult",
          "charges": [
            {"currency": "USD", "amount": "50"}
          ],
        },
      ],
    };

class _FakeClient extends HttpClient {
  final String detailsStatus;
  final bool hasEmptyActivityPlaceholder;
  final Duration detailsDelay;
  _FakeClient({
    this.detailsStatus = "Ok",
    this.hasEmptyActivityPlaceholder = false,
    this.detailsDelay = Duration.zero,
  });

  @override
  Future<String> postPage(
      String url, String param, Map<String, String> headers) async {
    final payload = jsonDecode(param.substring(4)) as Map<String, dynamic>;
    final act = payload['do'];
    if (act == 'load_package_details') {
      if (detailsDelay > Duration.zero) {
        await Future<void>.delayed(detailsDelay);
      }
      if (detailsStatus != "Ok") {
        return jsonEncode(
            {"status": "Error", "statusMessage": "boom", "data": []});
      }
      return jsonEncode({
        "status": "Ok",
        "dated": "2026-09-22",
        "hotel_type": [],
        "vehicle_type": [],
        "data": [
          "46",
          "Amboseli wild tour",
          "A wonderful trip.",
          "4",
          "4.5",
          [],
          "2",
          [
            _destinationRow(
              type: "Site",
              siteDetails: _siteDetails,
              activities: hasEmptyActivityPlaceholder ? [[]] : [],
            ),
            _destinationRow(type: "Hotel", siteDetails: _hotelDetails),
          ],
          _charges(),
          [
            ["Low", 20260101, 20261231],
            [],
            [],
          ],
        ],
      });
    }
    if (act == 'load_package') {
      return jsonEncode({"status": "Ok", "data": []});
    }
    if (act == 'load_package_reviews') {
      return jsonEncode({"status": "Ok", "data": [], "summary": {}});
    }
    return jsonEncode({
      "status": "Ok",
      "data": url.endsWith('get_settings.php') ? '{}' : [],
      "branding": []
    });
  }
}

void main() {
  late HttpClient previousConfigClient;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    previousConfigClient = config.configHttpClient;
    config.Globals.server = 'http://fake.local/';
    config.Globals.id = 'tp-test';
    config.Globals.residence = 'resident';
    config.Globals.currency = 'KES';
  });
  tearDown(() {
    config.configHttpClient = previousConfigClient;
    config.Globals.httpClientOverride = null;
  });

  testWidgets(
      'a package with a well-formed response actually shows its details',
      (tester) async {
    config.Globals.httpClientOverride = _FakeClient();
    await tester.pumpWidget(MaterialApp(
        home: TourPackage(
      packageid: '46',
      package_name: 'Amboseli wild tour',
      profile_image: [],
      rating: '4.5',
    )));
    await tester.pumpAndSettle();
    expect(find.textContaining('trip overview'), findsOneWidget);
    expect(find.textContaining('A wonderful trip.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets(
      'an empty activity placeholder does not prevent package details from loading',
      (tester) async {
    config.Globals.httpClientOverride =
        _FakeClient(hasEmptyActivityPlaceholder: true);
    await tester.pumpWidget(MaterialApp(
        home: TourPackage(
      packageid: '46',
      package_name: 'Amboseli wild tour',
      profile_image: [],
      rating: '4.5',
    )));
    await tester.pumpAndSettle();
    expect(find.textContaining('trip overview'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets(
      'the booking page loads a package with an empty activity placeholder',
      (tester) async {
    config.Globals.httpClientOverride =
        _FakeClient(hasEmptyActivityPlaceholder: true);
    await tester.pumpWidget(MaterialApp(
        home: reservation.TourPackageReservation(
      packageid: '46',
      package_name: 'Amboseli wild tour',
      profile_image: [],
      rating: '4.5',
    )));
    await tester.pumpAndSettle();
    expect(find.textContaining('manifest'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('a new booking never renders the previous package while loading',
      (tester) async {
    config.Globals.httpClientOverride = _FakeClient();
    await tester.pumpWidget(MaterialApp(
        home: reservation.TourPackageReservation(
      packageid: '46',
      package_name: 'Amboseli wild tour',
      profile_image: [],
      rating: '4.5',
    )));
    await tester.pumpAndSettle();
    expect(find.textContaining('manifest'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    config.Globals.httpClientOverride =
        _FakeClient(detailsDelay: const Duration(seconds: 1));
    await tester.pumpWidget(MaterialApp(
        home: reservation.TourPackageReservation(
      packageid: '47',
      package_name: 'Maasai Mara tour',
      profile_image: [],
      rating: '4.7',
    )));
    await tester.pump();

    expect(find.textContaining('manifest'), findsNothing);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.textContaining('manifest'), findsOneWidget);
  });

  testWidgets('saving a person returns to the package booking manifest',
      (tester) async {
    config.Globals.httpClientOverride = _FakeClient();
    await tester.pumpWidget(MaterialApp(
        home: reservation.TourPackageReservation(
      packageid: '46',
      package_name: 'Amboseli wild tour',
      profile_image: [],
      rating: '4.5',
    )));
    await tester.pumpAndSettle();

    final addPerson = find.byType(OutlinedButton);
    expect(addPerson, findsOneWidget);
    await tester.ensureVisible(addPerson);
    await tester.tap(addPerson);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Age *'), '30');
    await tester.enterText(find.widgetWithText(TextField, 'Names *'), 'Amina');
    await tester.enterText(
        find.widgetWithText(TextField, 'Nationality *'), 'Kenya');
    await tester.enterText(find.byType(TextField).last, 'A12345678');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Amina'), findsOneWidget);
  });

  testWidgets('a broken response shows a retry dialog instead of hanging blank',
      (tester) async {
    config.Globals.httpClientOverride = _FakeClient(detailsStatus: "Error");
    await tester.pumpWidget(MaterialApp(
        home: TourPackage(
      packageid: '46',
      package_name: 'Amboseli wild tour',
      profile_image: [],
      rating: '4.5',
    )));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining('trip overview'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
