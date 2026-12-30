import '../loading/rows.dart';
import 'device_tables.dart';

/// The same as the database's views `shown_entries` and `account_amounts`, worked out on the device.

/// The entries as the person should see them: what was read, with their corrections on top.
List<Row> shownEntries(DeviceTables tables) {
  final corrections = {for (final c in tables['corrections']) c['entry_id']: c};
  return [
    for (final e in tables['entries'])
      () {
        final c = corrections[e['id']];
        final changed = [...?(c?['changed'] as List?)?.cast<String>()];
        Object? shown(String column) => changed.contains(column) ? c![column] : e[column];
        return <String, Object?>{
          for (final column in const [
            'id',
            'user_id',
            'source',
            'currency',
            'outside_tail',
            'arrived_at',
            'created_at',
          ])
            column: e[column],
          for (final column in _correctable) column: shown(column),
          'tags': c?['tags'] ?? const <String>[],
          'changed': changed,
          'deleted_at': c?['deleted_at'],
          'paid_back_minor': c?['paid_back_minor'] ?? 0,
          'was_expected': c?['was_expected'] ?? false,
          'key': e['key'],
          'already_counted': e['already_counted'],
          'card_left': e['card_left'],
          // An amount the person typed is exact.
          'taka_is_rough': e['taka_is_rough'] == true && !changed.contains('taka_minor'),
        };
      }(),
  ];
}

const _correctable = [
  'kind', 'from_account', 'to_account', 'amount_minor', 'taka_minor', 'happened_at', 'party', 'note', 'label', //
];

/// Each account's amount: the newest one confirmed, and what entries did to it since.
List<Row> accountAmounts(DeviceTables tables) {
  final accounts = tables['accounts'];
  final byId = {for (final a in accounts) a['id']: a};
  final shown = shownEntries(tables).where((e) => e['deleted_at'] == null && e['already_counted'] != true).toList();
  final amounts = <Row>[];
  for (final a in accounts.where((a) => a['status'] != 'merged')) {
    // The account and every one merged into it, however many steps that takes.
    final ids = <Object?>{a['id']};
    for (var grew = true; grew;) {
      final more = accounts.where((m) => ids.contains(m['merged_into']) && !ids.contains(m['id'])).map((m) => m['id']);
      grew = more.isNotEmpty;
      ids.addAll(more.toList());
    }
    bool isCard(Object? id) => byId[id]?['type'] == 'card';
    final own = tables['balances'].where((b) => ids.contains(b['account_id']));
    // What is owed on a card says nothing about a bank account, so an amount only counts for the same sort.
    final fitting = own.where((b) => b['currency'] == 'BDT' && isCard(b['account_id']) == isCard(a['id'])).toList()
      ..sort((x, y) {
        final time = _time(y['confirmed_at']).compareTo(_time(x['confirmed_at']));
        return time != 0 ? time : '${x['id']}'.compareTo('${y['id']}');
      });
    if (fitting.isEmpty) continue;
    final b = fitting.first;
    final since = _time(b['confirmed_at']);
    var moved = 0;
    for (final e in shown) {
      final to = ids.contains(e['to_account']) ? 1 : 0, from = ids.contains(e['from_account']) ? 1 : 0;
      if (to == 0 && from == 0) continue;
      // Someone who types an old payment after counting has just remembered it, so it still changes the amount.
      if (!_time(e[e['source'] == 'manual' ? 'created_at' : 'happened_at']).isAfter(since)) continue;
      // A move between two halves of one account changes nothing.
      final taka = e['taka_minor'] ?? (e['currency'] == 'BDT' ? e['amount_minor'] : null) ?? 0;
      moved += (to - from) * (taka as num).toInt();
    }
    final typed = own.where((t) => t['source'] == 'typed').map((t) => _time(t['confirmed_at'])).toList()..sort();
    amounts.add({
      'account_id': a['id'],
      'user_id': a['user_id'],
      'confirmed_at': b['confirmed_at'],
      'source': b['source'],
      'amount_minor': (b['amount_minor']! as num).toInt() + (isCard(a['id']) ? -moved : moved),
      // The person typed something else than the messages say.
      'was_corrected': b['source'] == 'typed' && own.any((m) => m['source'] == 'message'),
      // When the person last said so themselves.
      'typed_at': typed.isEmpty ? null : typed.last.toIso8601String(),
    });
  }
  return amounts;
}

DateTime _time(Object? written) => DateTime.parse(written! as String);
