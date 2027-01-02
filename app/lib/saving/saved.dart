import '../loading/read_entries.dart';
import '../loading/rows.dart';
import '../money/account.dart';
import '../money/entry.dart';
import '../money/make_id.dart';
import '../money/my_money.dart';

/// What the server already has. The screens go by name, and the database goes by id, so this knows which belongs
/// to which. It also remembers each entry as the server knows it.
class Saved {
  Saved();

  factory Saved.from(Tables tables, MyMoney shown) {
    final saved = Saved();
    // An open account wins over a removed one with the same name.
    for (final isOpen in [false, true]) {
      for (final row in tables['accounts']) {
        if (row['status'] == 'merged') {
          saved._merged[row.text('id')] = row.text('id');
          continue; // its name is free again
        }
        if ((row['status'] == 'open') == isOpen) saved._accounts[row.text('name')] = row.text('id');
      }
    }
    for (final row in tables['investments']) {
      saved._investments[row.text('name')] = row.text('id');
    }
    final billName = billNames(tables);
    for (final row in tables['expected']) {
      if (row['direction'] == 'out') {
        saved._bills[billName(row.text('name'))] = row.text('id');
      } else {
        saved._expected[row['type'] == 'salary' ? 'Salary' : row.text('name')] = row.text('id');
      }
    }
    for (final entry in shown.entries) {
      saved.entries[entry.id] = entry;
    }
    for (final question in shown.questions) {
      for (final entry in question.holds) {
        saved.entries[entry.id] = entry;
      }
    }
    return saved;
  }

  /// To go back to, when what comes next can't be saved.
  Saved copy() => Saved()
    .._accounts.addAll(_accounts)
    .._merged.addAll(_merged)
    .._investments.addAll(_investments)
    .._bills.addAll(_bills)
    .._expected.addAll(_expected)
    .._entryIds.addAll(_entryIds)
    ..entries.addAll(entries);

  final _accounts = <String, String>{};

  /// Ids of the accounts that are part of another one, by what tells the account apart on the screens.
  final _merged = <String, String>{};
  final _investments = <String, String>{};
  final _bills = <String, String>{};
  final _expected = <String, String>{};
  final _entryIds = <String, String>{};

  /// Every entry the server has, deleted ones included, by the id the screens use.
  final entries = <String, Entry>{};

  /// Null for a name that is no account of the person, such as an investment.
  String? accountOrNull(String? name) => _accounts[name];

  /// These make an id for a name that is new. An account brings its own.
  String account(String name, {String key = ''}) => _accounts[name] ??= key.isEmpty ? makeId() : key;
  String investment(String name) => _investments[name] ??= makeId();
  String bill(String name) => _bills[name] ??= makeId();
  String expected(String name) => _expected[name] ??= makeId();

  /// The account keeps its id under its new name.
  String renamed(String old, String name) => _accounts[name] = _accounts.remove(old) ?? makeId();

  /// A [part] that is new gets its own key, so the row is found again after a reload.
  String merged(Account part, {bool isNew = false}) =>
      _merged[part.mark] ??= _accounts.remove(part.name) ?? (isNew && part.key.isNotEmpty ? part.key : makeId());
  String unmerged(Account part, String name) => _accounts[name] = _merged.remove(part.mark) ?? makeId();

  /// After an account got another name, the entries the server has go by that name too.
  void takeNamesFrom(MyMoney money) {
    final held = [for (final question in money.questions) ...question.holds];
    for (final entry in [...money.entries, ...held]) {
      if (entries.containsKey(entry.id)) entries[entry.id] = entry;
    }
  }

  /// An entry that an answer adds is called "answer-…" on the screens until everything is loaded again.
  String entry(String id) => id.startsWith('answer-') ? _entryIds[id] ??= makeId() : id;
}
