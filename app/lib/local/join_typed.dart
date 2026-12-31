import 'package:sumbeam_reader/sumbeam_reader.dart';

import '../loading/rows.dart';
import 'device_tables.dart';
import 'views.dart';

/// An entry the person typed and the bank's later message about it are one payment, as in `server/typed.ts`.
/// `reader/lib/src/typed.dart` decides which entries are one payment; this only changes the rows.
void joinTyped(DeviceTables tables) {
  final shown = shownEntries(tables).where((e) => e['deleted_at'] == null).toList();
  int taka(Row e) => ((e['taka_minor'] ?? e['amount_minor'])! as num).toInt();
  final categoryOf = {for (final c in tables['categories']) c['id']: c['name']};
  final typed =
      shown.where((e) => e['source'] == 'manual' && e['already_counted'] != true && e['currency'] == 'BDT').toList()
        ..sort(_byCreated);
  if (typed.isEmpty) return;
  final read = shown.where((e) => e['source'] == 'message' && (e['currency'] == 'BDT' || e['taka_minor'] != null));
  final messageTimes = {for (final m in tables['messages']) m['id']: m['created_at'] as String};

  ShownEntry entry(Row e, String knownAt, {String? category}) => ShownEntry(
    id: e['id']! as String,
    kind: e['kind']! as String,
    from: e['from_account'] as String?,
    to: e['to_account'] as String?,
    taka: taka(e),
    at: DateTime.parse(e['happened_at']! as String),
    knownAt: DateTime.parse(knownAt),
    party: e['party'] as String?,
    note: e['note'] as String?,
    label: e['label'] as String?,
    category: category,
  );
  String firstMessage(Row e) {
    final times = [
      for (final l in tables['entry_messages'])
        if (l['entry_id'] == e['id']) DateTime.parse(messageTimes[l['message_id']]!),
    ]..sort();
    return (times.firstOrNull ?? DateTime.utc(1970)).toIso8601String();
  }

  final finalId = finalAccount([
    for (final a in tables['accounts']) (id: a['id']! as String, mergedInto: a['merged_into'] as String?),
  ]);
  final pairs = pairTyped(
    [
      for (final e in typed)
        entry(
          e,
          e['created_at']! as String,
          category:
              categoryOf[_restOf(tables['entry_categories'].where((c) => c['entry_id'] == e['id']))?['category_id']]
                  as String?,
        ),
    ],
    [for (final e in read) entry(e, firstMessage(e))],
    finalId,
  );
  for (final pair in pairs) {
    final mine = tables.find('corrections', {'entry_id': pair.typed.id});
    final json = pair.toJson();
    if (tables.find('corrections', {'entry_id': pair.read.id}) == null) {
      tables.add('corrections', {
        'entry_id': pair.read.id,
        'changed': json['changed'],
        for (final column in const ['party', 'note', 'label', 'kind', 'from_account', 'to_account'])
          column: json[column],
        'was_expected': mine?['was_expected'] ?? false,
        'paid_back_minor': mine?['paid_back_minor'] ?? 0,
      });
    }
    moveEntryWork(tables, pair.typed.id, pair.read.id, withCorrections: false);
    tables.delete('entries', (e) => e['id'] == pair.typed.id);
  }
}

/// What the person did on one entry moves to another, as when two entries turn out to be one payment.
void moveEntryWork(DeviceTables tables, Object? from, Object? to, {bool withCorrections = true}) {
  for (final table in [if (withCorrections) 'corrections', 'card_fee_choices', 'entry_categories']) {
    if (tables[table].any((row) => row['entry_id'] == to)) continue;
    for (final row in tables[table].where((row) => row['entry_id'] == from)) {
      row['entry_id'] = to;
    }
  }
  for (final table in const ['investment_moves', 'expected_times']) {
    for (final row in tables[table].where((row) => row['entry_id'] == from)) {
      row['entry_id'] = to;
    }
  }
  // A part of a split that went with the entry that goes now goes with the one that stays, never with itself.
  for (final row in tables['entry_categories'].where((row) => row['linked_entry_id'] == from)) {
    row['linked_entry_id'] = row['entry_id'] == to ? null : to;
  }
}

/// The part that holds the entry's own category (T13). Rows from before splitting have one part only.
Row? _restOf(Iterable<Row> parts) => parts.where((p) => p['is_rest'] != false).firstOrNull ?? parts.firstOrNull;

int _byCreated(Row a, Row b) {
  final time = DateTime.parse(a['created_at']! as String).compareTo(DateTime.parse(b['created_at']! as String));
  return time != 0 ? time : '${a['id']}'.compareTo('${b['id']}');
}
