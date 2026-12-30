import 'package:sumbeam_reader/sumbeam_reader.dart';
import 'package:test/test.dart';

void main() {
  final arrived = DateTime.utc(2026, 12, 21, 4);

  test('reads each dated line, with what kind it is', () {
    final got = statementLines(
      'SAMPLE BANK CREDIT CARD STATEMENT\n'
      'Total Amount Due BDT 18,450.00\n'
      '01 Dec 2026 PREVIOUS BALANCE 9,000.00\n'
      '05 Dec 2026 PAYMENT RECEIVED THANK YOU 10,000.00 CR\n'
      '09/12/2026 10/12/2026 CORNER CAFE DHAKA 560.00\n'
      '14 Dec 2026 SAMPLE SHOP DHAKA BDT 1,240.00\n'
      '15 Dec 2026 SAMPLE SHOP DHAKA REFUND 240.00 CR\n'
      '22 Dec 2026 LATE PAYMENT FEE 575.00\n'
      '23 Dec 2026 VAT ON FEE 86.25',
      arrived,
    );
    expect(got.whole, isTrue);
    expect(
      [for (final l in got.lines) (dayText(l.on), l.words, l.amount.minor, l.kind)],
      [
        ('2026-12-05', 'PAYMENT RECEIVED THANK YOU', 1000000, LineKind.cardPayment),
        ('2026-12-09', 'CORNER CAFE DHAKA', 56000, LineKind.purchase),
        ('2026-12-14', 'SAMPLE SHOP DHAKA', 124000, LineKind.purchase),
        ('2026-12-15', 'SAMPLE SHOP DHAKA REFUND', 24000, LineKind.refund),
        // "LATE PAYMENT FEE" names a payment, but it is charged, so it is a fee.
        ('2026-12-22', 'LATE PAYMENT FEE', 57500, LineKind.fee),
        ('2026-12-23', 'VAT ON FEE', 8625, LineKind.fee),
      ],
    );
  });

  test('a dated line it cannot read makes the statement not whole', () {
    final got = statementLines('05 Dec 2026 SAMPLE SHOP 100.00\n05 12 2026 ODD SHOP 50.00', arrived);
    expect((got.lines.length, got.whole), (1, false));
  });

  test('a line with a dollar amount keeps its currency, and comes back the same from JSON', () {
    final line = statementLines('11 Dec 2026 ONLINE STORE USD 29.99', arrived).lines.single;
    expect(line.amount, const Money(2999, 'USD'));
    expect(StatementLine.fromJson(line.toJson()).toJson(), line.toJson());
  });
}
