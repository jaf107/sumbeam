import 'dart:convert';

import 'package:sumbeam_reader/sumbeam_reader.dart';
import 'package:test/test.dart';

void main() {
  test('a plain two-column table', () {
    final text = htmlToText('''
      <style>td{color:#111}</style><p>Dear Cardholder:</p><p>A transaction was made using your card:</p><table>
      <tr><td><b>Merchant Name</b></td><td>SAMPLE SHOP</td></tr><tr><td>Transacted Amount</td><td>1,250.00</td></tr>
      <tr><td>Transacted Currency</td><td>BDT</td></tr><tr><td>Available Balance</td><td>50,000.00</td></tr>
      <tr><td>Card Number (Only last 4 digits)</td><td>***3333</td></tr></table>''');
    final result = read(maskLongNumbers(text), DateTime.utc(2026, 12, 10, 6)) as Understood;
    final r = result.reading;
    expect((r.kind, r.amount.minor, r.fromTail, r.balance?.minor), (Kind.spend, 125000, '3333', 5000000));
  });

  test('a layout table around a details table, with an unclosed row', () {
    const html =
        '<table><tr><td><h1>Bank</h1><table><tr><tr><td>Amount:</td><td></td><td>TK&nbsp;500.00<br>(Debit)</td></tr>'
        '<tr><td>Account:</td><td>021***222</td></tr></table></td></tr></table>';
    expect(htmlToText(html), 'Bank\n| Amount: | TK 500.00 (Debit) |\n| Account: | 021***222 |');
  });

  test('Word markup and comments leave no trace', () {
    const html =
        '<style><!-- p {margin:0} --></style><table><tr><td><p>Card Number<o:p></o:p></p></td><td><p>500000**4444</p></td></tr></table>';
    expect(htmlToText(html), '| Card Number | 500000**4444 |');
  });

  test('html is preferred, plain text is the fallback, and nested parts are found', () {
    Map<String, Object?> part(String type, String text) => {
      'mimeType': type,
      'body': {'data': base64Url.encode(utf8.encode(text)).replaceAll('=', '')},
    };
    Map<String, Object?> mail(List<Object?> parts) => {
      'payload': {
        'mimeType': 'multipart/mixed',
        'parts': [
          {'mimeType': 'multipart/alternative', 'parts': parts},
        ],
        'headers': [
          {'name': 'From', 'value': '"Bank <A>" <Alerts@Bank.example>'},
        ],
      },
    };
    final plain = part('text/plain', '৳ plain');
    expect(emailText(mail([plain, part('text/html', '<div>৳ html</div>')])), '৳ html');
    expect(emailText(mail([plain])), '৳ plain');
    expect(emailSender(mail([plain])), 'alerts@bank.example');
  });

  test('long numbers are masked, dates and amounts are not', () {
    expect(
      maskLongNumbers('card 5000001234563333, phone 01700-000123, on 2026-12-20 for 1,234,567.00'),
      'card ************3333, phone *******0123, on 2026-12-20 for 1,234,567.00',
    );
  });
}
