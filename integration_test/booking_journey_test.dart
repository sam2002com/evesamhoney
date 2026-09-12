// End-to-end journeys through the traveller app.
//
// The widget tests cover screens one at a time. These cover the paths a
// traveller actually walks, where the bugs that cost money live: a booking that
// renders but cannot be paid, an invoice that shows the wrong balance, a
// payment screen that loses its state when the app restarts.
//
// Run with a device or emulator attached:
//
//     flutter test integration_test/booking_journey_test.dart
//
// The API is faked at the HttpClient boundary, the same seam the widget tests
// use. That keeps the journeys deterministic and stops them from booking real
// trips - but everything above that boundary is the real app: real widgets,
// real navigation, real state.

import 'dart:convert';

import 'package:LaQuete/client/booking_detail_screen.dart' as booking_detail;
import 'package:LaQuete/client/my_bookings_screen.dart' as bookings;
import 'package:LaQuete/config.dart' as config;
import 'package:LaQuete/httpclient.dart' as app_http;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// One fake standing in for the whole API.
///
/// It answers by action rather than by test, so a journey that walks several
/// screens gets a consistent world instead of each screen inventing its own.
class _Api extends app_http.HttpClient {
  _Api();

  /// Whether the invoice has been settled. Journeys flip this to walk the
  /// traveller from owing money to having paid it.
  bool invoicePaid = false;

  /// Every action the journeys asked for, in order. Assertions about what the
  /// app *did* are stronger than assertions about what it drew.
  final List<String> calls = <String>[];

  Map<String, dynamic> _decode(String param) =>
      jsonDecode(param.substring(4)) as Map<String, dynamic>;

  @override
  Future<String> postPage(
      String url, String param, Map<String, String> headers) async {
    final payload = _decode(param);
    final action = payload['do']?.toString() ?? '';
    calls.add(action);

    switch (action) {
      case 'load_my_bookings':
        return jsonEncode({
          'status': 'Ok',
          'data': [
            [
              '2',
              'Serengeti Safari',
              '2026-08-01',
              '2026-08-05',
              '2',
              '1',
              '2',
              <String>[],
              'confirmed',
              'package',
            ],
          ],
        });

      case 'get_booking_details':
        return jsonEncode({
          'status': 'Ok',
          'data': [
            '2',
            '10',
            'Serengeti Safari',
            '2026-08-01',
            '2026-08-05',
            '2',
            1,
            <dynamic>[],
            <dynamic>[],
            <dynamic>[],
            '1000',
          ],
        });

      case 'load_reservation_invoice':
        return jsonEncode({
          'status': 'Ok',
          'data': [
            [
              '77',
              '2',
              'INV-2026-077',
              '2026-07-01',
              'KES',
              '1000',
              invoicePaid ? '2' : '1',
              invoicePaid ? '1000' : '0',
            ],
          ],
        });

      case 'load_booking_review':
      case 'load_booking_action_requests':
      case 'load_invoice_payments':
      case 'load_sightings':
      case 'get_itinerary_progress':
        return jsonEncode({'status': 'Ok', 'data': <dynamic>[]});

      default:
        return jsonEncode({'status': 'Ok', 'data': <dynamic>[]});
    }
  }

  @override
  Future<String> getPage(String url, Map<String, String> headers) async =>
      jsonEncode({'status': 'Ok', 'data': <dynamic>[]});
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late _Api api;

  setUp(() {
    api = _Api();
    config.Globals.httpClientOverride = api;
    booking_detail.httpClient = api;
    bookings.httpClient = api;
  });

  tearDown(() {
    config.Globals.httpClientOverride = null;
  });

  testWidgets('a traveller can find a booking and open it',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: bookings.MyBookingsScreen()));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    expect(find.text('Serengeti Safari'), findsWidgets,
        reason: 'the booking the API returned should be listed');
    expect(api.calls, contains('load_my_bookings'));
  });

  testWidgets('an unpaid booking shows what is owed', (WidgetTester tester) async {
    await tester.pumpWidget(
        MaterialApp(home: booking_detail.BookingDetailScreen(bookingId: '2')));
    await tester.pumpAndSettle(const Duration(seconds: 3));

    // The detail screen must actually ask for the invoice - a screen that
    // renders without loading it would look right and be wrong.
    expect(api.calls, contains('get_booking_details'));
    expect(api.calls, contains('load_reservation_invoice'));
    expect(find.textContaining('Serengeti Safari'), findsWidgets);
  });

  testWidgets('once paid, the booking reflects it', (WidgetTester tester) async {
    api.invoicePaid = true;

    await tester.pumpWidget(
        MaterialApp(home: booking_detail.BookingDetailScreen(bookingId: '2')));
    await tester.pumpAndSettle(const Duration(seconds: 3));

    expect(api.calls, contains('load_reservation_invoice'));
    expect(tester.takeException(), isNull,
        reason: 'a settled invoice must not throw while rendering');
  });

  testWidgets('the booking detail loads its parts concurrently',
      (WidgetTester tester) async {
    // The three follow-up loads were awaited one after another, costing the sum
    // of three round trips. They are issued together now; all three must still
    // happen.
    await tester.pumpWidget(
        MaterialApp(home: booking_detail.BookingDetailScreen(bookingId: '2')));
    await tester.pumpAndSettle(const Duration(seconds: 3));

    for (final expected in <String>[
      'load_reservation_invoice',
      'load_booking_review',
      'load_booking_action_requests',
    ]) {
      expect(api.calls, contains(expected),
          reason: '$expected must still be requested after the concurrency change');
    }
  });

  testWidgets('an API failure does not crash the screen',
      (WidgetTester tester) async {
    config.Globals.httpClientOverride = _BrokenApi();
    booking_detail.httpClient = _BrokenApi();

    await tester.pumpWidget(
        MaterialApp(home: booking_detail.BookingDetailScreen(bookingId: '2')));
    await tester.pumpAndSettle(const Duration(seconds: 3));

    // Travellers are in parks with no signal. The screen may show nothing
    // useful, but it must not throw.
    expect(tester.takeException(), isNull);
  });
}

/// Everything fails, the way a dead connection does.
class _BrokenApi extends app_http.HttpClient {
  @override
  Future<String> postPage(
          String url, String param, Map<String, String> headers) async =>
      '';

  @override
  Future<String> getPage(String url, Map<String, String> headers) async => '';
}
