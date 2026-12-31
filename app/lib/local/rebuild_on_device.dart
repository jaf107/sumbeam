import 'dart:convert';

import 'package:sumbeam_reader/sumbeam_reader.dart';

import '../loading/rows.dart';
import 'check_statements.dart';
import 'columns.dart';
import 'device_tables.dart';
import 'join_typed.dart';

/// Rebuilds the person's entries, balances and Inbox questions from what was read in their messages, the same way
/// `server/ledger.ts` does on the server. Safe to run any number of times, because the person's corrections are kept
/// in their own table and never touched.
({int entries, int questions}) rebuildOnDevice(DeviceTables tables) {
  _readAgain(tables);
  final banks = bankNames([
    for (final m in tables['messages'])
      if (m['channel'] == 'email' && (m['sender_name'] as String? ?? '').isNotEmpty)
        (sender: m['sender']! as String, name: m['sender_name']! as String),
  ]);
  _nameAccounts(tables, banks);

  final shopAnswers = _sameShopAnswers(tables);
  final readings = {for (final r in tables['readings']) r['message_id']: r};
  final accounts = [...tables['accounts']]..sort(_byCreated);
  final result = ledger(
    [
      for (final m in tables['messages'])
        if (readings[m['id']] case final r?)
          Message.fromJson({
            'id': m['id'],
            'channel': m['channel'],
            'sender': m['sender'],
            'receivedAt': m['received_at'],
            'result': r['result'],
          }),
    ],
    [
      for (final a in accounts)
        AccountRow.fromJson({
          ...a,
          'gone_at': const {'open', 'closed'}.contains(a['status']) ? null : a['status_at'] ?? a['created_at'],
          'closed_at': a['status'] == 'closed' ? a['status_at'] ?? a['created_at'] : null,
        }),
    ],
    banks: banks,
    answeredAccounts: {
      for (final q in tables['questions'])
        if (q['type'] == 'new_account' && q['answer'] != null) q['key']! as String,
    },
    answeredParts: {
      for (final q in tables['questions'])
        if (q['type'] == 'shared_payment' && q['answer'] != null) ...((q['detail']! as Row)['parts']! as List).cast(),
    },
    shops: {
      for (final s in tables['shops'])
        if (s['category_id'] != null) (s['name']! as String).toUpperCase(): s['category_id']! as String,
    },
    shopAnswers: shopAnswers,
    rates: dayRates(tables['rates']),
  );
  final kept = {for (final e in result.entries) e['key']};
  _keepKeys(tables, result.entries, kept);

  // Save the entries, and which messages each was made from.
  final ids = <Object?>{};
  for (final e in result.entries) {
    final values = {
      for (final MapEntry(:key, :value) in e.entries)
        if (key != 'messages') key: value,
    };
    final row = tables.find('entries', {'key': e['key']}) ?? tables.add('entries', {'key': e['key']})!;
    row.addAll(values);
    ids.add(row['id']);
    final links = [for (final m in e['messages']! as List) m as Row];
    tables.delete(
      'entry_messages',
      (l) => l['entry_id'] == row['id'] && !links.any((m) => m['message'] == l['message_id']),
    );
    for (final m in links) {
      final link =
          tables.find('entry_messages', {'entry_id': row['id'], 'message_id': m['message']}) ??
          tables.add('entry_messages', {'user_id': tables.person, 'entry_id': row['id'], 'message_id': m['message']})!;
      link['tails'] = m['tails'];
    }
  }
  _keepPersonsWork(tables, ids);
  tables.delete('balances', (b) => b['source'] == 'message');
  for (final s in result.balances) {
    tables.add('balances', {
      'account_id': s['account'],
      'amount_minor': s['minor'],
      'currency': s['currency'],
      'confirmed_at': s['at'],
      'source': 'message',
      'message_id': s['message'],
    });
  }
  tables.delete('entries', (e) => e['source'] == 'message' && !ids.contains(e['id']));
  _saveBills(tables, result.bills);

  joinTyped(tables);

  // Nothing is asked about an entry the person deleted.
  final deleted = {
    for (final c in tables['corrections'])
      if (c['deleted_at'] != null) c['entry_id'],
  };
  for (final e in tables['entries']) {
    if (deleted.contains(e['id'])) kept.remove(e['key']);
  }
  final asked = <String, Row>{
    for (final q in [...result.questions, ...statementQuestions(tables)])
      if ([...?(q['about'] as List?)].every(kept.contains)) q['key']! as String: q,
  };
  for (final q in asked.values) {
    final row = tables.find('questions', {'key': q['key']});
    if (row != null) {
      row['detail'] = q['detail'];
    } else {
      tables.add('questions', {'user_id': tables.person, 'key': q['key'], 'type': q['type'], 'detail': q['detail']});
    }
  }
  // An answered question stays, so the answer still counts and can be undone.
  tables.delete('questions', (q) => q['answer'] == null && !asked.containsKey(q['key']));
  return (entries: result.entries.length, questions: asked.length);
}

/// The same as on the server: the person's answers to "Are these one shop?" (C31), the name kept or null for
/// "Different shops". The kept name takes the category one of the names had, unless it has one.
Map<String, String?> _sameShopAnswers(DeviceTables tables) {
  final answers = <String, String?>{};
  for (final q in tables['questions']) {
    if (q['type'] != 'same_shop' || q['answer'] == null) continue;
    final detail = q['detail']! as Row;
    final isSame = (q['answer']! as Row)['chose'] == 'Same shop';
    answers[q['key']! as String] = isSame ? detail['keep']! as String : null;
    if (!isSame) continue;
    final keep = (detail['keep']! as String).toUpperCase();
    final names = {for (final n in detail['names']! as List) ((n as Row)['name']! as String).toUpperCase()};
    final category = ([
      ...tables['shops'].where((s) => names.contains(s['name']) && s['category_id'] != null),
    ]..sort((a, b) => '${a['name']}'.compareTo('${b['name']}'))).firstOrNull?['category_id'];
    if (category == null) continue;
    final row = tables.find('shops', {'name': keep});
    if (row == null) {
      tables.add('shops', {'name': keep, 'category_id': category});
    } else {
      row['category_id'] ??= category;
    }
  }
  return answers;
}

/// The same as on the server: a bill the person typed or skipped, or one from a locked file, is never changed, and
/// neither is the month around it.
void _saveBills(DeviceTables tables, List<Row> bills) {
  for (final b in bills) {
    final billedOn = DateTime.parse(b['billed_on']! as String);
    bool isNear(Row p) => DateTime.parse(p['billed_on']! as String).difference(billedOn).inDays.abs() < 25;
    final isPersons = tables['card_bills'].any(
      (p) =>
          p['card_id'] == b['card'] &&
          p['currency'] == b['currency'] &&
          (p['came_by'] != 'email' || p['skipped'] == true) &&
          isNear(p),
    );
    if (isPersons) continue;
    final same = {'card_id': b['card'], 'billed_on': b['billed_on'], 'currency': b['currency']};
    final row = tables.find('card_bills', same) ?? tables.add('card_bills', same)!;
    row.addAll({
      'due_on': b['due_on'],
      'amount_minor': b['amount_minor'],
      'minimum_minor': b['minimum_minor'],
      'message_id': b['message'],
    });
  }
}

int _byCreated(Row a, Row b) {
  final time = DateTime.parse(a['created_at']! as String).compareTo(DateTime.parse(b['created_at']! as String));
  return time != 0 ? time : '${a['id']}'.compareTo('${b['id']}');
}

/// Reads messages again when the rules have improved since. This works only while their text is still kept.
void _readAgain(DeviceTables tables) {
  final messages = {for (final m in tables['messages']) m['id']: m};
  for (final r in tables['readings']) {
    final m = messages[r['message_id']];
    final text = m?['body'] as String?;
    if (text == null || (r['reader_version'] as num? ?? 0) >= readerVersion) continue;
    final receivedAt = DateTime.parse(m!['received_at']! as String).toUtc();
    final result = read(text, receivedAt);
    final was = _shop(r['result']), shop = _shop(plain(result));
    // What the person said about a shop also counts for its better name.
    final old = was == null || shop == null || shop == was ? null : tables.find('shops', {'name': was});
    if (old != null) tables.add('shops', {'name': shop, 'category_id': old['category_id']});
    r['result'] = plain(result);
    r['pieces'] = keptPieces(text, receivedAt);
    r['reader_version'] = readerVersion;
  }
}

String? _shop(Object? result) => (((result as Row?)?['reading'] as Row?)?['party'] as String?)?.toUpperCase();

/// Gives accounts that still have the name Sumbeam made from an address the bank's own name.
void _nameAccounts(DeviceTables tables, BankNames banks) {
  final accounts = tables['accounts'];
  final better = betterAccountNames([
    for (final a in accounts)
      (
        id: a['id']! as String,
        name: a['name']! as String,
        firstName: a['first_name'] as String?,
        tails: [...?(a['tails'] as List?)?.cast<String>()],
      ),
  ], banks);
  for (final b in better) {
    tables.find('accounts', {'id': b.id})!['name'] = b.name;
  }
}

/// An earlier copy of a message can arrive late and become the entry's first message. Keep the same row.
void _keepKeys(DeviceTables tables, List<Row> entries, Set<Object?> kept) {
  final entryOf = {for (final e in tables['entries']) e['id']: e};
  final before = [
    for (final l in tables['entry_messages'])
      if (entryOf[l['entry_id']]?['key'] case final key?) (key: key, message: l['message_id']),
  ];
  final keys = {for (final b in before) b.key};
  final leaving = {
    for (final b in before)
      if (!kept.contains(b.key)) b.message: b.key,
  };
  final renamed = <Object?>{};
  for (final e in entries) {
    if (keys.contains(e['key'])) continue;
    final old = [for (final m in e['messages']! as List) leaving[(m as Row)['message']]]
        .where((key) => key != null && !renamed.contains(key))
        .firstOrNull;
    if (old == null) continue;
    renamed.add(old);
    if (tables.find('entries', {'key': e['key']}) == null) {
      if (tables.find('entries', {'key': old}) case final row?) giveKey(tables, row, e['key']! as String);
    }
  }
}

/// Gives the entry its new key, and the id that goes with it, so another device that saw the messages in another order
/// has the same id. What points at the entry follows it.
void giveKey(DeviceTables tables, Row entry, String key) {
  final id = tables.idFromKey('entries', {...entry, 'key': key})!;
  for (final link in links.where((l) => l.target == 'entries')) {
    for (final row in tables[link.table].where((r) => r[link.column] == entry['id'])) {
      row[link.column] = id;
    }
  }
  // The fee charge the person kept names an entry too, without a link in the database.
  for (final year in tables['card_fee_years'].where((y) => y['kept_charge'] == entry['id'])) {
    year['kept_charge'] = id;
  }
  entry
    ..['key'] = key
    ..['id'] = id;
}

/// When two entries turn out to be one payment, what the person did on the entry that goes moves to the one that stays.
void _keepPersonsWork(DeviceTables tables, Set<Object?> staying) {
  final links = tables['entry_messages'];
  final moves = <Object?, Object?>{};
  for (final gone in links.where((l) => !staying.contains(l['entry_id']))) {
    final stays = links.where((l) => l['message_id'] == gone['message_id'] && staying.contains(l['entry_id']));
    if (stays.isNotEmpty) moves.putIfAbsent(gone['entry_id'], () => stays.first['entry_id']);
  }
  for (final MapEntry(key: from, value: to) in moves.entries) {
    moveEntryWork(tables, from, to);
  }
}

/// A reader result as plain maps and lists, the way the database keeps JSON.
Object? plain(Object? value) => jsonDecode(jsonEncode(value));

/// The words that decided how a message was read. They outlive its text, so nothing else is in them.
String keptPieces(String text, DateTime receivedAt) => jsonEncode([
  for (final p in explain(text, receivedAt).pieces) {'what': p.what.name, 'words': p.words, 'says': ?p.says?.code},
]);
