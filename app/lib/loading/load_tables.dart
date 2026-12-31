import '../server/server_calls.dart';
import 'rows.dart';

/// Which tables the app needs, and what of each. The server only ever sends the person's own rows.
const _tables = {
  'accounts': 'select=*&order=created_at,id',
  'account_amounts': 'select=*&order=account_id',
  'shown_entries': 'select=*&deleted_at=is.null&order=created_at,id',
  'entry_messages': 'select=entry_id,message_id,tails,messages(channel,received_at)&order=entry_id,message_id',
  'entry_categories': 'select=entry_id,category_id,amount_minor,is_rest,linked_entry_id&order=entry_id,category_id',
  'categories': 'select=id,name,hidden&order=position,name',
  'shops': 'select=name,category_id&order=name',
  'investments': 'select=*&untracked_at=is.null&order=created_at,id',
  'investment_moves': 'select=*&order=moved_on.desc,id',
  'investment_values': 'select=*&order=checked_on.desc,investment_id',
  'expected': 'select=*&stopped_at=is.null&order=created_at,id',
  'card_bills': 'select=*&order=billed_on.desc,id',
  'card_fee_rules': 'select=*&order=card_id,position,id',
  'card_fee_years': 'select=*&order=starts_on.desc.nullslast,id',
  'card_fee_choices': 'select=*&order=entry_id',
  // Without the PDF, which is fetched only when the person opens it.
  'card_statements': 'select=id,card_id,message_id,billed_on,lines&order=billed_on.desc,id',
  // Only open ones. An answer can be taken back until the app closes.
  'questions': 'select=id,key,type,detail&answered_at=is.null&order=created_at.desc,id',
  'settings': 'select=*',
};

/// The server never sends more rows than this at once.
const _pageSize = 1000;

Future<Tables> loadTables(ServerCalls calls) async {
  Future<List<Row>> all(String table, String what) async {
    final rows = <Row>[];
    while (true) {
      final page = await calls.get('/rest/v1/$table?$what&limit=$_pageSize&offset=${rows.length}') as List;
      rows.addAll(page.cast<Row>());
      if (page.length < _pageSize) return rows;
    }
  }

  // All at the same time, so the slowest one decides how long it takes.
  final [gmail, person, ...tables] = await Future.wait<Object?>([
    calls.get('/functions/v1/gmail/status'),
    calls.get('/auth/v1/user'),
    for (final MapEntry(key: table, value: what) in _tables.entries) all(table, what),
  ]);
  return Tables(
    Map.fromIterables(_tables.keys, tables.cast()),
    gmail: (gmail as Row)['connection'] as Row?,
    signIns: _signIns(person as Row),
  );
}

/// A code sent to the account's own address always opens it, also when the person signed up with Google. So email is
/// listed whenever there is an address.
List<Row> _signIns(Row person) => [
  for (final row in [...?(person['identities'] as List?)?.cast<Row>()])
    if (row['provider'] != 'email') row,
  if (person.text('email') case final email when email.isNotEmpty)
    {
      'provider': 'email',
      'identity_data': {'email': email},
    },
];
