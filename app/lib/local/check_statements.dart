import 'package:sumbeam_reader/sumbeam_reader.dart';

import '../loading/rows.dart';
import 'device_tables.dart';
import 'views.dart';

/// Inbox questions about each card statement (CC18): a line with no entry, an entry with another amount, an entry
/// the statement doesn't have, and a bill the person typed that the statement says otherwise. Each question's `about`
/// names the entries it is about, as the ledger's questions do.
List<Row> statementQuestions(DeviceTables tables) {
  final shown = [
    for (final e in shownEntries(tables))
      if (e['deleted_at'] == null) e,
  ];
  return [
    for (final s in tables['card_statements']) ..._check(s, shown),
    for (final s in tables['card_statements']) ?_billDiffers(tables, s),
  ];
}

const _near = 3; // days between a purchase and the day the bank booked it

List<Row> _check(Row statement, List<Row> shown) {
  final card = statement['card_id'];
  final lines = [for (final l in statement['lines']! as List) StatementLine.fromJson(l as Row)];
  if (lines.isEmpty) return const [];
  final from = lines.map((l) => l.on).reduce((a, b) => a.isBefore(b) ? a : b);
  final to = lines.map((l) => l.on).reduce((a, b) => a.isAfter(b) ? a : b);
  final own = [
    for (final e in shown)
      if (e['from_account'] == card || e['to_account'] == card) e,
  ];
  final used = <Object?>{};
  final asked = <Row>[];
  String key(String what) => 'statement:${statement['message_id']}:$what';
  bool fits(Row e, StatementLine line) =>
      !used.contains(e['id']) &&
      (e['to_account'] == card) == (line.kind == LineKind.cardPayment || line.kind == LineKind.refund) &&
      (_day(e).difference(line.on).inDays).abs() <= _near;

  final left = <(int, StatementLine)>[];
  for (final (i, line) in lines.indexed) {
    final same = own.where(
      (e) => fits(e, line) && e['currency'] == line.amount.currency && e['amount_minor'] == line.amount.minor,
    );
    if (same.firstOrNull case final e?) {
      used.add(e['id']);
    } else {
      left.add((i, line));
    }
  }
  for (final (i, line) in left) {
    final detail = {'statement': statement['id'], 'card': card, 'line': line.toJson()};
    final shop = own.where((e) => fits(e, line) && _sameShop(e, line)).firstOrNull;
    if (shop != null) {
      used.add(shop['id']);
      // A foreign purchase shows in taka on the statement, and an entry the person changed is theirs.
      if (shop['currency'] != line.amount.currency || _isPersons(shop)) continue;
      asked.add({
        'key': key('$i'),
        'type': 'statement_amount',
        'detail': {...detail, 'entry': shop['key']},
        'about': [shop['key']],
      });
    } else {
      asked.add({'key': key('$i'), 'type': 'statement_line', 'detail': detail, 'about': const <Object?>[]});
    }
  }
  // Only a statement read whole can say an entry is missing from it, and only inside its own days.
  if (statement['whole'] != true) return asked;
  for (final e in own) {
    final day = _day(e);
    if (used.contains(e['id']) || _isPersons(e) || day.isBefore(from) || day.isAfter(to)) continue;
    asked.add({
      'key': key('entry:${e['key']}'),
      'type': 'statement_entry',
      'detail': {'statement': statement['id'], 'card': card, 'entry': e['key']},
      'about': [e['key']],
    });
  }
  return asked;
}

/// The statement's total, when the person typed another one for the same bill. Their bill stays until they choose.
Row? _billDiffers(DeviceTables tables, Row statement) {
  final result = tables.find('readings', {'message_id': statement['message_id']})?['result'];
  if (result is! Row || result['status'] != 'bill') return null;
  final bill = Bill.fromJson(result['bill']! as Row);
  final typed = tables['card_bills'].where(
    (b) =>
        b['card_id'] == statement['card_id'] &&
        b['came_by'] != 'email' &&
        b['currency'] == bill.total.currency &&
        b['amount_minor'] != null &&
        DateTime.parse(b.text('billed_on')).difference(bill.billedOn).inDays.abs() < 25,
  );
  final mine = typed.firstOrNull;
  if (mine == null || mine['amount_minor'] == bill.total.minor) return null;
  return {
    'key': 'bill_differs:${statement['message_id']}',
    'type': 'bill_differs',
    'detail': {
      'statement': statement['id'],
      'card': statement['card_id'],
      'amount_minor': bill.total.minor,
      'typed_minor': mine['amount_minor'],
    },
    'about': const <Object?>[],
  };
}

bool _isPersons(Row e) => e['source'] != 'message' || (e['changed']! as List).isNotEmpty;

/// The first word of the shop's name, of three letters or more, stands in the bank's words.
bool _sameShop(Row e, StatementLine line) {
  final word = RegExp(r'[A-Za-z]{3,}').firstMatch(e.text('party'))?[0];
  return word != null && line.words.toUpperCase().contains(word.toUpperCase());
}

DateTime _day(Row e) {
  final dhaka = DateTime.parse(e.text('happened_at')).toUtc().add(const Duration(hours: 6));
  return DateTime.utc(dhaka.year, dhaka.month, dhaka.day);
}
