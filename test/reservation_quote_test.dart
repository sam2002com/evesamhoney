import 'package:flutter_test/flutter_test.dart';
import 'package:LaQuete/client/tour_package_reservation_status.dart';

void main() {
  group('the approved cost of a reservation', () {
    test('is read from the row the server appends', () {
      final q = ReservationQuote.fromRow(['USD', '1000.00', '16', '160.00', '1160.00']);
      expect(q, isNotNull);
      expect(q!.currency, 'USD');
      expect([q.subtotal, q.taxRate, q.tax, q.total], ['1000.00', '16', '160.00', '1160.00']);
    });

    test('is absent until the reservation is approved', () {
      expect(ReservationQuote.fromRow(null), isNull);
      expect(ReservationQuote.fromRow([]), isNull);
      expect(ReservationQuote.fromRow(['USD', '1']), isNull);
    });
  });
}
