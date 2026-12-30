import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/local/device_tables.dart';
import 'package:sumbeam/local/rebuild_on_device.dart';
import 'package:sumbeam/local/statements.dart';
import 'package:sumbeam_reader/sumbeam_reader.dart';

/// CC18 with invented PDFs (test/pdfs/): one with no password, one locked with the card's last four digits "1234",
/// and one locked with another password. They show one invented statement of card ••1234.
void main() {
  final open = File('test/pdfs/plain.pdf').readAsBytesSync();
  final lastFour = File('test/pdfs/last_four.pdf').readAsBytesSync();
  final other = File('test/pdfs/other_password.pdf').readAsBytesSync();
  const message = '00000000-0000-4000-8000-0000000000a1';
  const sender = 'cards@bank-a.example';
  final arrived = DateTime.utc(2026, 12, 21, 4);

  /// A card ending 1234, and the statement email, read from its words alone.
  (DeviceTables, String) setUp([String card = '00000000-0000-4000-8000-0000000000c1']) {
    final tables = DeviceTables(person: '00000000-0000-4000-8000-000000000001');
    tables.add('accounts', {
      'id': card,
      'name': 'Card A',
      'type': 'card',
      'tails': ['1234'],
      'senders': [sender],
      'status': 'open',
      'created_at': '2026-12-01T00:00:00Z',
    })!;
    const text = 'Your card e-statement for December is attached.';
    tables.add('messages', {
      'id': message,
      'channel': 'email',
      'sender': sender,
      'external_id': 'gmail-1',
      'received_at': arrived.toIso8601String(),
      'body': text,
    });
    tables.add('readings', {
      'message_id': message,
      'result': plain(read(text, arrived)),
      'reader_version': readerVersion,
    });
    return (tables, card);
  }

  Future<void> keep(DeviceTables tables, KeptOnPhone kept, Uint8List pdf) => keepStatement(
    tables,
    kept,
    message: message,
    pdf: pdf,
    sender: sender,
    emailText: 'Your card e-statement for December is attached.',
    receivedAt: arrived,
  );

  test('opens a PDF with no password, or with the card’s last four digits, and nothing else', () async {
    expect(await pdfText(open, const []), contains('Total Amount Due BDT 18,450.00'));
    expect(await pdfText(lastFour, const ['0000']), isNull);
    expect(await pdfText(lastFour, const ['0000', '1234']), contains('SAMPLE SHOP'));
    expect(await pdfText(other, const ['1234']), isNull);
  });

  test('a statement locked with the last four digits becomes the card’s bill, with its lines', () async {
    final (tables, card) = setUp();
    await keep(tables, KeptWhileOpen(), lastFour);
    rebuildOnDevice(tables);
    final bill = tables['card_bills'].single;
    expect(
      (bill['card_id'], bill['amount_minor'], bill['due_on'], bill['came_by']),
      (card, 1845000, '2027-01-22', 'email'),
    );
    final statement = tables['card_statements'].single;
    expect(((statement['lines']! as List).length, statement['whole']), (4, true));
    // No entry on the card has any of its lines yet, so each is asked about.
    expect(tables['questions'].where((q) => q['type'] == 'statement_line').length, 4);
  });

  test('a file that stays locked shows as a locked bill, and the person’s password opens it and is kept', () async {
    final (tables, card) = setUp();
    final kept = KeptWhileOpen();
    await keep(tables, kept, other);
    rebuildOnDevice(tables);
    expect(tables['card_bills'].single['came_by'], 'locked_file');
    expect(tables['card_bills'].single['amount_minor'], isNull);

    expect(await openWithPassword(tables, kept, card, 'wrong'), isFalse);
    expect(kept.read(billPasswordKey(card)), isNull);
    expect(await openWithPassword(tables, kept, card, 'AB01011234'), isTrue);
    rebuildOnDevice(tables);
    expect(kept.read(billPasswordKey(card)), 'AB01011234');
    expect((tables['card_bills'].single['came_by'], tables['card_bills'].single['amount_minor']), ('email', 1845000));
    expect((tables['card_statements'].single['lines']! as List).length, 4);

    // The next bill opens by itself with the saved password.
    final next = setUp().$1;
    await keep(next, kept, other);
    expect(next['card_bills'].where((b) => b['came_by'] == 'locked_file'), isEmpty);
  });

  test('a typed bill stays, and a statement that says otherwise asks', () async {
    final (tables, card) = setUp();
    tables.add('card_bills', {
      'card_id': card,
      'billed_on': '2026-12-20',
      'amount_minor': 1800000,
      'came_by': 'person',
    });
    await keep(tables, KeptWhileOpen(), lastFour);
    rebuildOnDevice(tables);
    expect(tables['card_bills'].single['amount_minor'], 1800000);
    final asked = tables['questions'].singleWhere((q) => q['type'] == 'bill_differs');
    expect((asked['detail']! as Map)['amount_minor'], 1845000);
  });

  test('each line is matched to an entry; a different amount, a missing line and an extra entry are asked', () async {
    final (tables, _) = setUp();
    for (final (i, at, text) in [
      (1, '2026-12-09T08:00:00Z', 'You spent BDT 560.00 at CORNER CAFE. Card ***1234'),
      (2, '2026-12-14T08:00:00Z', 'You spent BDT 1,200.00 at SAMPLE SHOP. Card ***1234'),
      (3, '2026-12-12T08:00:00Z', 'You spent BDT 300.00 at ODD SHOP. Card ***1234'),
    ]) {
      final id = '00000000-0000-4000-8000-0000000000b$i';
      tables.add('messages', {'id': id, 'channel': 'email', 'sender': sender, 'received_at': at, 'body': text});
      tables.add('readings', {
        'message_id': id,
        'result': plain(read(text, DateTime.parse(at))),
        'reader_version': readerVersion,
      });
    }
    await keep(tables, KeptWhileOpen(), lastFour);
    rebuildOnDevice(tables);
    final asked = [
      for (final q in tables['questions'])
        if ((q['type']! as String).startsWith('statement_'))
          (q['type'], ((q['detail']! as Map)['line'] as Map?)?['words']),
    ]..sort((a, b) => '$a'.compareTo('$b'));
    expect(asked, [
      ('statement_amount', 'SAMPLE SHOP DHAKA'),
      ('statement_entry', null),
      ('statement_line', 'LATE PAYMENT FEE'),
      ('statement_line', 'PAYMENT RECEIVED THANK YOU'),
    ]);
  });
}
