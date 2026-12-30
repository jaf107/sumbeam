import 'dart:convert';
import 'dart:typed_data';

import 'package:pdfrx/pdfrx.dart';
import 'package:sumbeam_reader/sumbeam_reader.dart';

import '../loading/rows.dart';
import '../lock/kept_on_phone.dart';
import 'device_tables.dart';
import 'rebuild_on_device.dart';

/// Card statements that come as a PDF in a bill email (CC18). Only the phone reads them, and keeps them in
/// `card_statements`. A password the person typed is kept on this phone only, never in a table.

/// Where a card's bill password is kept, by the card's id.
String billPasswordKey(String card) => 'bill-password:$card';

/// The text of a PDF, opened with no password or with one of [passwords]. Null when none opens it.
Future<String?> pdfText(Uint8List pdf, Iterable<String> passwords) async {
  final tries = passwords.iterator;
  try {
    final document = await PdfDocument.openData(pdf, passwordProvider: () => tries.moveNext() ? tries.current : null);
    try {
      return [for (final page in document.pages) (await page.loadText())?.fullText ?? ''].join('\n');
    } finally {
      await document.dispose();
    }
  } on PdfPasswordException {
    return null;
  }
}

/// Opens the PDF of a statement email, with each open card's last four digits and each saved password, and keeps it
/// with its card. A file that stays locked is kept too, and its card shows "It arrived locked" until the person types
/// the password or the amount. A file whose card isn't sure is left, and the person types the bill as before.
Future<void> keepStatement(
  DeviceTables tables,
  KeptOnPhone kept, {
  required String message,
  required Uint8List pdf,
  required String sender,
  required String emailText,
  required DateTime receivedAt,
}) async {
  final cards = _openCards(tables);
  final passwords = {
    for (final card in cards)
      for (final tail in card.list('tails').cast<String>())
        if (tail.length == 4) tail,
    for (final card in cards) ?kept.read(billPasswordKey(card.text('id'))),
  };
  final text = await pdfText(pdf, passwords);
  if (text != null) {
    _keepRead(tables, message, pdf, text, receivedAt);
    return;
  }
  final card = _cardOf(cards, emailText, sender);
  if (card == null) return;
  final billedOn = dayText(_day(receivedAt));
  tables.add('card_statements', {
    'card_id': card,
    'message_id': message,
    'billed_on': billedOn,
    'pdf': base64Encode(pdf),
  });
  tables.add('card_bills', {'card_id': card, 'billed_on': billedOn, 'came_by': 'locked_file', 'message_id': message});
}

/// The password that opens a kept statement: none, the card's last four digits, or the one the person saved.
Future<String?> passwordFor(DeviceTables tables, KeptOnPhone kept, Row statement) async {
  final card = tables.find('accounts', {'id': statement['card_id']});
  final tries = [
    '',
    ...?card?.list('tails').where((t) => t.length == 4),
    ?kept.read(billPasswordKey(statement.text('card_id'))),
  ];
  final pdf = base64Decode(statement.text('pdf'));
  for (final password in tries) {
    if (await pdfText(pdf, [password]) != null) return password;
  }
  return null;
}

/// Tries [password] on the card's locked statements. Keeps it on this phone when it opens one.
/// With nothing locked, it is kept as it is, for the next bill.
Future<bool> openWithPassword(DeviceTables tables, KeptOnPhone kept, String card, String password) async {
  final locked = [...tables['card_statements'].where((s) => s['card_id'] == card && _isLocked(tables, s))];
  var opened = locked.isEmpty;
  for (final s in locked) {
    final pdf = base64Decode(s.text('pdf'));
    final text = await pdfText(pdf, [password]);
    if (text == null) continue;
    final message = tables.find('messages', {'id': s['message_id']})!;
    tables.delete('card_statements', (row) => identical(row, s));
    // The locked bill goes only while the person hasn't typed one.
    tables.delete(
      'card_bills',
      (b) => b['message_id'] == s['message_id'] && b['came_by'] == 'locked_file' && b['amount_minor'] == null,
    );
    _keepRead(tables, message.text('id'), pdf, text, DateTime.parse(message.text('received_at')).toUtc());
    opened = true;
  }
  if (opened) kept.write(billPasswordKey(card), password);
  return opened;
}

bool _isLocked(DeviceTables tables, Row statement) =>
    (tables.find('readings', {'message_id': statement['message_id']})?['result'] as Map?)?['status'] != 'bill';

/// Saves what an opened PDF says: the bill as the message's reading, and its lines with the PDF.
void _keepRead(DeviceTables tables, String message, Uint8List pdf, String pdfText, DateTime receivedAt) {
  final text = maskLongNumbers(cleanText(pdfText));
  final result = read(text, receivedAt);
  if (result is! Bill) return;
  final cards = [
    for (final card in _openCards(tables))
      if (card.list('tails').cast<String>().any((t) => t.endsWith(result.cardTail) || result.cardTail.endsWith(t)))
        card,
  ];
  if (cards.length != 1) return;
  final reading = tables.find('readings', {'message_id': message})!;
  reading
    ..['result'] = plain(result)
    ..['reader_version'] = readerVersion
    ..['pieces'] = keptPieces(text, receivedAt);
  final row = tables.find('messages', {'id': message})!;
  if (row['body'] != null) row['body'] = text;
  final lines = statementLines(text, receivedAt);
  tables.add('card_statements', {
    'card_id': cards.single['id'],
    'message_id': message,
    'billed_on': dayText(result.billedOn),
    'pdf': base64Encode(pdf),
    'lines': [for (final line in lines.lines) line.toJson()],
    'whole': lines.whole,
  });
}

List<Row> _openCards(DeviceTables tables) => [
  for (final a in tables['accounts'])
    if (a['type'] == 'card' && a['status'] == 'open') a,
];

/// The one open card whose digits the email shows, or else the one card from that sender. Null when not sure.
String? _cardOf(List<Row> cards, String text, String sender) {
  bool shows(Row card) =>
      card.list('tails').cast<String>().any((t) => t.length >= 3 && RegExp('(?<!\\d)$t(?!\\d)').hasMatch(text));
  final named = cards.where(shows).toList();
  if (named.length == 1) return named.single.text('id');
  final fromSender = cards.where((c) => c.list('senders').contains(sender)).toList();
  return named.isEmpty && fromSender.length == 1 ? fromSender.single.text('id') : null;
}

DateTime _day(DateTime at) {
  final dhaka = at.toUtc().add(const Duration(hours: 6));
  return DateTime.utc(dhaka.year, dhaka.month, dhaka.day);
}
