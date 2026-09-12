import 'package:LaQuete/component/vehicle_seat_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The seat plan lives in `vehicle.seating` as a character grid and was never
/// shown to anybody. These pin down the reading of it.
///
/// The plans below are the real ones, copied out of the production `vehicle`
/// table, CRLF and all - the column stores Windows line endings, and a parser
/// that splits on "\n" alone leaves a stray carriage return that becomes a
/// phantom cell at the end of every row.
void main() {
  const kcw099e = "00xx3\r\n00x00\r\nxxx00\r\n00x00\r\n00x00\r\n"
      "00x00\r\n00x00\r\n00x00\r\n00x00\r\n00000";
  const kcc199e = "00x00\r\n00x00";
  const kcw001a = "00x00\r\n00x00\r\nxxx00\r\n00x00";

  group('reading the plan', () {
    test('counts the passenger seats and not the driver', () {
      // 00xx3 -> 2, xxx00 -> 2, 00000 -> 5, and seven rows of 00x00 -> 28.
      expect(VehicleSeatMap.seatCount(kcw099e), 37);
      expect(VehicleSeatMap.seatCount(kcc199e), 8);
      expect(VehicleSeatMap.seatCount(kcw001a), 14);
    });

    test('CRLF does not become a phantom seat', () {
      expect(VehicleSeatMap.seatCount(kcc199e),
          VehicleSeatMap.seatCount(kcc199e.replaceAll("\r\n", "\n")),
          reason: 'the same plan must read the same either way');
    });

    test('a vehicle with no plan on file has nothing to draw', () {
      expect(VehicleSeatMap.hasPlan(""), isFalse);
      expect(VehicleSeatMap.hasPlan("   "), isFalse);
      expect(VehicleSeatMap.hasPlan("\r\n\r\n"), isFalse);
      // A field holding only spacing describes no vehicle.
      expect(VehicleSeatMap.hasPlan("xxxxx\r\nxxxxx"), isFalse);
    });

    test('a real plan does', () {
      expect(VehicleSeatMap.hasPlan(kcw099e), isTrue);
      expect(VehicleSeatMap.hasPlan(kcc199e), isTrue);
    });

    test('blank lines are dropped rather than drawn as empty bands', () {
      expect(VehicleSeatMap.seatCount("00x00\r\n\r\n00x00"), 8);
    });

    test('a driver-only plan still counts as a plan, with no seats', () {
      expect(VehicleSeatMap.hasPlan("3"), isTrue);
      expect(VehicleSeatMap.seatCount("3"), 0);
    });
  });

  group('the words the server uses for a seat', () {
    test('are recognised', () {
      final m = seatStatusOf({1: 'booked', 2: 'occupied', 3: 'reserved', 4: 'empty'});
      expect(m[1], SeatStatus.booked);
      expect(m[2], SeatStatus.occupied);
      expect(m[3], SeatStatus.reserved);
      expect(m[4], SeatStatus.empty);
    });

    test('whatever their case or spacing', () {
      final m = seatStatusOf({1: ' Booked ', 2: 'OCCUPIED'});
      expect(m[1], SeatStatus.booked);
      expect(m[2], SeatStatus.occupied);
    });

    test('and a word this build has never heard draws available, not a crash',
        () {
      // An app in the field outlives the server it was written against.
      final m = seatStatusOf({1: 'held-for-vip', 2: ''});
      expect(m[1], SeatStatus.empty);
      expect(m[2], SeatStatus.empty);
    });
  });

  group('drawing the plan', () {
    Future<void> pump(WidgetTester tester, String plan,
        {Map<int, SeatStatus> status = const {}}) async {
      // Wrapped in a scroll view because that is where it lives: both the
      // vehicle booking screen and the amenity detail page put it inside a
      // scrolling list. A ten-row plan is taller than a phone.
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: VehicleSeatMap(plan: plan, status: status),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('every seat is drawn, numbered in reading order',
        (tester) async {
      await pump(tester, kcc199e);
      for (var n = 1; n <= 8; n++) {
        expect(find.text('$n'), findsOneWidget, reason: 'seat $n must be drawn');
      }
      expect(find.text('9'), findsNothing, reason: 'and no more than that');
    });

    testWidgets('seats use the artwork named for their status', (tester) async {
      await pump(tester, kcc199e, status: {
        2: SeatStatus.booked,
        3: SeatStatus.reserved,
        4: SeatStatus.occupied,
      });

      final assets = tester
          .widgetList<Image>(find.byType(Image))
          .map((i) => (i.image as AssetImage).assetName)
          .toList();

      // Five empty (8 seats less the three given a status), one of each of the
      // others, plus one legend swatch per status shown.
      expect(assets.where((a) => a.contains('seat_empty')).length, 5 + 1);
      expect(assets.where((a) => a.contains('seat_booked')).length, 1 + 1);
      expect(assets.where((a) => a.contains('seat_reserved')).length, 1 + 1);
      expect(assets.where((a) => a.contains('seat_occupied')).length, 1 + 1);
    });

    testWidgets('with no status given, every seat is available', (tester) async {
      await pump(tester, kcc199e);
      final assets = tester
          .widgetList<Image>(find.byType(Image))
          .map((i) => (i.image as AssetImage).assetName)
          .toList();
      expect(assets.where((a) => a.contains('seat_empty')).length, 8 + 1);
      // Nothing claims to be booked, reserved or occupied: no data records it.
      for (final other in ['seat_booked', 'seat_reserved', 'seat_occupied']) {
        expect(assets.where((a) => a.contains(other)).length, 0,
            reason: '$other must not appear without data behind it');
      }
    });

    testWidgets('the key lists only the states actually on screen',
        (tester) async {
      await pump(tester, kcc199e);
      expect(find.text('Available'), findsOneWidget);
      expect(find.text('Booked'), findsNothing);
      expect(find.text('Reserved'), findsNothing);
      expect(find.text('Occupied'), findsNothing);
    });

    testWidgets('the driver is shown, and is not one of the four states',
        (tester) async {
      await pump(tester, kcw099e);
      expect(find.text('Driver'), findsOneWidget);
      expect(find.byIcon(Icons.airline_seat_recline_normal), findsWidgets);

      // The driver is not counted as a sellable seat.
      expect(find.text('37 seats'), findsOneWidget);
    });

    testWidgets('a plan without a driver does not offer one in the key',
        (tester) async {
      await pump(tester, kcc199e);
      expect(find.text('Driver'), findsNothing);
    });

    testWidgets('the front of the vehicle is marked', (tester) async {
      await pump(tester, kcw099e);
      expect(find.text('Front of vehicle'), findsOneWidget);
    });

    testWidgets('an empty plan draws nothing at all', (tester) async {
      await pump(tester, "");
      expect(find.byType(Image), findsNothing);
      expect(find.text('Front of vehicle'), findsNothing);
    });

    testWidgets('a long plan lays out without overflowing', (tester) async {
      // Ten rows on a narrow phone is the case that overflows if the cells do
      // not shrink to fit.
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            child: SingleChildScrollView(
              child: VehicleSeatMap(plan: kcw099e, capacity: "20 seats"),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('37 seats · Capacity 20 seats'), findsOneWidget);
    });
  });
}
