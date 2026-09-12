import 'dart:convert';

import 'package:LaQuete/client/booking_detail_screen.dart' as booking_detail;
import 'package:LaQuete/client/homepage_client.dart' as home;
import 'package:LaQuete/client/my_bookings_screen.dart' as bookings;
import 'package:LaQuete/config.dart' as config;
import 'package:LaQuete/httpclient.dart' as app_http;
import 'package:LaQuete/payments/payment_paypal.dart' as payment;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeHttpClient extends app_http.HttpClient {
  int requestCount = 0;

  @override
  Future<String> postPage(String url, String param, Map<String, String> headers) async {
    requestCount += 1;
    if (url.endsWith('get_settings.php')) {
      return jsonEncode({'status': 'Ok', 'data': '0800'});
    }
    if (url.endsWith('get_tourism.php')) {
      return jsonEncode({'status': 'Ok', 'data': []});
    }
    return jsonEncode({'status': 'Ok', 'data': []});
  }

  @override
  Future<String> getPage(String url, Map<String, String> headers) async {
    requestCount += 1;
    return jsonEncode({'status': 'Ok', 'data': []});
  }
}

class _BookingReviewFakeHttpClient extends app_http.HttpClient {
  int requestCount = 0;
  bool reviewSaved = false;

  Map<String, dynamic> _decodeParam(String param) {
    return jsonDecode(param.substring(4)) as Map<String, dynamic>;
  }

  @override
  Future<String> postPage(String url, String param, Map<String, String> headers) async {
    requestCount += 1;
    final payload = _decodeParam(param);
    final action = payload['do'];

    if (action == 'get_booking_details') {
      return jsonEncode({
        'status': 'Ok',
        'data': [
          '1',
          '10',
          'Serengeti Safari',
          '2026-08-01',
          '2026-08-05',
          '99',
          1,
          [],
          [
            ['101', '1', 'Arrival and check-in', 'park', 'Nairobi National Park', '["Game drive","Lunch"]', '08:00', '09:00', '09:30', '12:30', '1', 'done', '2026-08-10 09:00:00', '2026-08-10 12:30:00', 'All set', 'Host Sarah', 'Safari Van', 'Driver Ben', 'tickets/booking_1/itinerary_1/air_ticket_1.pdf', 'Flight ticket.pdf', '2026-08-10 08:00:00'],
          ],
          [],
          '1000',
        ],
      });
    }

    if (action == 'load_reservation_invoice') {
      return jsonEncode({'status': 'Ok', 'data': []});
    }

    if (action == 'load_booking_review') {
      return jsonEncode({
        'status': 'Ok',
        'data': reviewSaved
            ? [
                ['9', '5', 'Amazing trip', '2026-08-10 10:00:00'],
              ]
            : [],
      });
    }

    if (action == 'save_booking_review') {
      reviewSaved = true;
      return jsonEncode({'status': 'Ok', 'data': '', 'statusMessage': 'Review saved successfully'});
    }

    return jsonEncode({'status': 'Ok', 'data': []});
  }

  @override
  Future<String> getPage(String url, Map<String, String> headers) async {
    requestCount += 1;
    return jsonEncode({'status': 'Ok', 'data': []});
  }
}

class _BookingActionFakeHttpClient extends app_http.HttpClient {
  bool requestSaved = false;

  Map<String, dynamic> _decodeParam(String param) {
    return jsonDecode(param.substring(4)) as Map<String, dynamic>;
  }

  @override
  Future<String> postPage(String url, String param, Map<String, String> headers) async {
    final payload = _decodeParam(param);
    final action = payload['do'];

    if (action == 'get_booking_details') {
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
          [],
          [],
          [],
          '1000',
        ],
      });
    }

    if (action == 'load_reservation_invoice' || action == 'load_booking_review') {
      return jsonEncode({'status': 'Ok', 'data': []});
    }

    if (action == 'load_booking_action_requests') {
      return jsonEncode({
        'status': 'Ok',
        'data': requestSaved
            ? [
                ['21', '2', 'cancel', '', '', 'Need to cancel due to change of plans', 'pending', '', '2026-08-12 11:00:00', ''],
              ]
            : [],
      });
    }

    if (action == 'submit_booking_action_request') {
      requestSaved = true;
      return jsonEncode({'status': 'Ok', 'data': '', 'statusMessage': 'Request submitted successfully'});
    }

    return jsonEncode({'status': 'Ok', 'data': []});
  }

  @override
  Future<String> getPage(String url, Map<String, String> headers) async {
    return jsonEncode({'status': 'Ok', 'data': []});
  }
}

class _InvoicePaymentFakeHttpClient extends app_http.HttpClient {
  bool paymentRecorded = false;
  double? recordedAmount;

  @override
  Future<String> postPage(String url, String param, Map<String, String> headers) async {
    final payload = jsonDecode(param.substring(4)) as Map<String, dynamic>;
    final action = payload['do'];

    if (action == 'get_invoice') {
      return jsonEncode({
        'status': 'Ok',
        'data': ['1', '10', 'INV-001', '2026-08-12', 'KES', '25000', '1', '1', '25000', '0', '0', '', '', ''],
      });
    }

    if (action == 'load_invoice_payments') {
      return jsonEncode({
        'status': 'Ok',
        'data': [
          ['1', '1', '10', 'PAY-001', 'RCT-001', 'paypal', 'paypal', 'USD', '1200', '2500', '1300', 'paid', 'Tester', '2026-08-12 10:00:00'],
        ],
      });
    }

    if (action == 'create_paypal_order') {
      return jsonEncode({
        'status': 'Ok',
        'data': {
          'id': 'ORDER-123',
          'links': [
            {'rel': 'payer-action', 'href': 'https://example.com/pay'},
          ],
        },
      });
    }

    if (action == 'record_invoice_payment') {
      paymentRecorded = true;
      recordedAmount = (payload['amount'] as num).toDouble();
      return jsonEncode({
        'status': 'Ok',
        'data': {'receipt_no': 'RCT-001'},
      });
    }

    return jsonEncode({'status': 'Ok', 'data': []});
  }
}

void main() {
  late _FakeHttpClient fakeClient;

  setUp(() {
    fakeClient = _FakeHttpClient();
    config.Globals.httpClientOverride = fakeClient;
    home.httpClient = fakeClient;
    bookings.httpClient = fakeClient;
    config.Globals.server = 'http://fake.local/';
    config.Globals.deviceid = 'TEST-DEVICE';
    config.Globals.loggedin = true;
    config.Globals.names = 'Tester';
    config.Globals.email = 'tester@example.com';
    config.Globals.image = '';
    config.Globals.currency = 'KES';
  });

  tearDown(() {
    config.Globals.httpClientOverride = null;
  });

  testWidgets('home tab renders without layout exceptions', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: home.ClientHomePage(initialTab: 0),
      ),
    );

    // The safari hero rains, so this tree never goes quiet and pumpAndSettle
    // would wait for a stillness that never comes. Bounded pumps give the four
    // loads their frames without asking the weather to stop.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    expect(find.text('LaQuete'), findsOneWidget);
    expect(find.text('Search your destination'), findsOneWidget);
    expect(find.text('Custom Booking'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(fakeClient.requestCount, greaterThan(0));
  });

  testWidgets('booking tab pull to refresh reloads bookings', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: bookings.MyBookingsScreen(showBottomNav: false),
      ),
    );

    await tester.pumpAndSettle();
    final initialRequests = fakeClient.requestCount;

    expect(find.text('My Bookings'), findsAtLeastNWidgets(1));
    expect(find.text('No bookings found'), findsOneWidget);

    await tester.drag(find.byType(ListView).first, const Offset(0, 300));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(fakeClient.requestCount, greaterThan(initialRequests));
    expect(tester.takeException(), isNull);
  });

  testWidgets('booking detail shows and saves trip review', (WidgetTester tester) async {
    final reviewClient = _BookingReviewFakeHttpClient();
    config.Globals.httpClientOverride = reviewClient;
    booking_detail.httpClient = reviewClient;

    await tester.pumpWidget(
      MaterialApp(
        home: booking_detail.BookingDetailScreen(bookingId: '1'),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Trip review'), findsOneWidget);
    await tester.ensureVisible(find.text('Itinerary'));
    await tester.tap(find.text('Itinerary'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Open live map'));
    expect(find.text('Open live map'), findsOneWidget);
    expect(find.text('Completed: Day 1'), findsOneWidget);
    // The itinerary labels this row "Tour guide", not "Host": the wording
    // was changed deliberately and consistently across the UI, and the row is
    // suppressed entirely when the guide and the driver are the same person.
    expect(find.text('Tour guide: Host Sarah'), findsOneWidget);
    expect(find.text('Vehicle: Safari Van'), findsOneWidget);
    expect(find.text('Driver: Driver Ben'), findsOneWidget);
    expect(find.text('Open ticket'), findsOneWidget);
    expect(find.text('Submit review'), findsOneWidget);

    await tester.ensureVisible(find.text('Trip review'));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.star_border_rounded).at(4));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Great safari and service');
    await tester.pump();
    await tester.ensureVisible(find.text('Submit review'));
    await tester.pump();
    await tester.tap(find.text('Submit review'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Update review'), findsOneWidget);
    expect(find.text('Reviewed on 2026-08-10 10:00:00'), findsOneWidget);
    expect(reviewClient.reviewSaved, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('booking detail submits booking management requests', (WidgetTester tester) async {
    final actionClient = _BookingActionFakeHttpClient();
    config.Globals.httpClientOverride = actionClient;
    booking_detail.httpClient = actionClient;

    await tester.pumpWidget(
      MaterialApp(
        home: booking_detail.BookingDetailScreen(bookingId: '2'),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Booking management'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Reschedule'), findsOneWidget);
    expect(find.text('Request changes'), findsOneWidget);

    await tester.ensureVisible(find.text('Cancel'));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Need to cancel due to change of plans');
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();

    expect(find.text('Cancellation'), findsOneWidget);
    expect(find.text('PENDING'), findsOneWidget);
    expect(actionClient.requestSaved, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('invoice payment page renders elegant payment details', (WidgetTester tester) async {
    final invoiceClient = _InvoicePaymentFakeHttpClient();
    config.Globals.httpClientOverride = invoiceClient;
    payment.httpCLient = invoiceClient;
    config.Globals.currency = 'USD';
    config.Globals.deviceid = 'TEST-DEVICE';

    await tester.pumpWidget(
      MaterialApp(
        home: payment.PaypalPayment(invoice_id: '1', package_name: 'Serengeti Safari'),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Serengeti Safari'), findsOneWidget);
    expect(find.text('Pay invoice'), findsOneWidget);
    expect(find.text('Remaining balance'), findsOneWidget);
    expect(find.text('Retry Payment'), findsOneWidget);
    expect(find.text('Payment history'), findsOneWidget);
    expect(find.text('Pay a custom amount'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
