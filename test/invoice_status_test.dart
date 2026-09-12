import 'package:flutter_test/flutter_test.dart';

import 'package:LaQuete/client/booking_detail_screen.dart';

/// Whether an invoice has been paid.
///
/// The app compared amount_paid against amount_due. That column holds only the
/// most recent payment - a booking taken as a deposit and then a balance ends
/// with the balance in it, which is less than the invoice was for - so a fully
/// settled invoice appeared under "Unpaid invoices" in the traveller's booking.
/// The office's status codes decide it, and every other screen in the system
/// already read them that way.

void main() {
  group('the office has settled it', () {
    test('status 2 is paid, whatever the column says', () {
      expect(invoiceIsPaid('2', '25000', '0'), isTrue);
      expect(invoiceBalance('2', '25000', '0'), '0.00');
    });

    test('status 99 is paid', () {
      expect(invoiceIsPaid('99', '25000', '0'), isTrue);
    });

    test('the instalment case that started this', () {
      // A 10,000 deposit then a 15,000 balance. The row keeps only the last.
      expect(invoiceIsPaid('2', '25000', '15000'), isTrue,
          reason: 'paid in two parts is still paid');
      expect(invoiceBalance('2', '25000', '15000'), '0.00',
          reason: 'and nothing is still owed on it');
    });
  });

  group('it has not', () {
    test('awaiting approval', () => expect(invoiceIsPaid('0', '100', '0'), isFalse));
    test('awaiting payment', () => expect(invoiceIsPaid('1', '100', '0'), isFalse));

    test('a part payment against an invoice still open', () {
      expect(invoiceIsPaid('1', '25000', '10000'), isFalse);
      expect(invoiceBalance('1', '25000', '10000'), '15000.00');
    });

    test('cancelled is not paid', () {
      expect(invoiceIsPaid('97', '100', '100'), isFalse);
      expect(invoiceIsPaid('98', '100', '100'), isFalse);
    });
  });

  group('anything unfamiliar', () {
    test('falls back to the money', () {
      expect(invoiceIsPaid('xyz', '100', '100'), isTrue);
      expect(invoiceIsPaid('xyz', '100', '40'), isFalse);
    });

    test('but an invoice for nothing is not a paid one', () {
      expect(invoiceIsPaid('', '0', '0'), isFalse,
          reason: 'zero against zero used to read as settled');
    });

    test('words are read as well as codes', () {
      expect(invoiceIsPaid('Paid', '100', '0'), isTrue);
      expect(invoiceIsPaid('Pending', '100', '100'), isFalse);
      expect(invoiceIsPaid('  UNPAID  ', '100', '100'), isFalse);
    });

    test('currency symbols and separators do not confuse it', () {
      expect(invoiceIsPaid('xyz', 'KES 25,000.00', 'KES 25,000.00'), isTrue);
      expect(invoiceBalance('1', 'KES 25,000.00', 'KES 10,000.00'), '15000.00');
    });
  });

  group('what the traveller ends up seeing', () {
    test('a settled invoice never shows a balance', () {
      for (final status in ['2', '99', 'paid']) {
        expect(invoiceBalance(status, '25000', '1'), '0.00', reason: status);
      }
    });

    test('an open one shows exactly what is left', () {
      expect(invoiceBalance('1', '25000', '0'), '25000.00');
      expect(invoiceBalance('0', '500.50', '100.25'), '400.25');
    });

    test('and overpayment is not a negative balance', () {
      expect(invoiceBalance('1', '100', '150'), '0.00');
    });
  });
}
