import '../money/entry.dart';
import 'rows.dart';

/// Turns the entry tables into the entries the screens show.
class ReadEntries {
  ReadEntries(this._tables, this._accounts) {
    for (final row in _tables['categories']) {
      _categories[row.text('id')] = row.text('name');
    }
    // The rest part holds the entry's own category; the others are the parts of a split (T13).
    for (final row in _tables['entry_categories']) {
      final (id, name) = (row.text('entry_id'), _categories[row['category_id']]);
      if (name == null) continue;
      if (row['is_rest'] != false) {
        _categoryOf[id] ??= name;
      } else {
        final link = row.textOrNull('linked_entry_id');
        _partsOf.putIfAbsent(id, () => []).add(Part(name, row.amount('amount_minor')!, goesWith: link));
      }
    }
    for (final row in _tables['shops']) {
      if (_categories[row['category_id']] case final category?) _shops[row.text('name')] = category;
    }
    for (final row in [..._tables['entry_messages']]..sort(latestMessageFirst)) {
      _messages.putIfAbsent(row.text('entry_id'), () => []).add(row.text('message_id'));
      _channels.putIfAbsent(row.text('entry_id'), () => {}).add((row['messages']! as Row).text('channel'));
    }
    final investments = {for (final row in _tables['investments']) row.text('id'): row.text('name')};
    for (final move in _tables['investment_moves']) {
      final name = investments[move['investment_id']];
      if (move.textOrNull('entry_id') case final entry? when name != null) {
        _investmentOf[entry] = (name, isIn: move['type'] == 'put_in');
      }
    }
  }

  final Tables _tables;

  /// Names by id.
  final Map<String, String> _accounts;
  late final _cards = {
    for (final row in _tables['accounts'])
      if (row['type'] == 'card') row['id'],
  };
  late final _ownKinds = {for (final row in _tables['settings']) ...row.list('own_income_kinds')};
  final _categories = <String, String>{};
  final _categoryOf = <String, String?>{};
  final _partsOf = <String, List<Part>>{};
  final _shops = <String, String>{};
  final _channels = <String, Set<String>>{};
  final _messages = <String, List<String>>{};
  final _investmentOf = <String, (String, {bool isIn})>{};

  /// The category of each shop the person has sorted, under the shop's name as the entries write it.
  Map<String, String> get learned => {
    for (final row in _tables['shown_entries']) _nameOf(row): ?_shops[row.text('party').toUpperCase()],
  };

  List<Entry> get all => [for (final row in _tables['shown_entries']) ?_entry(row)];

  /// Null for foreign money until its cost in taka is known, because a guess would make every total wrong.
  Entry? _entry(Row row) {
    final amount = row.amount('taka_minor') ?? (row['currency'] == 'BDT' ? row.amount('amount_minor') : null);
    if (amount == null) return null;
    final id = row.text('id');
    final (from, to) = (_accounts[row['from_account']], _accounts[row['to_account']]);
    final label = row.textOrNull('label');
    if (label == 'share_paid_back') return null; // already taken off the purchase
    final investment = _investmentOf[id];
    final kind = investment != null || label == 'interest_given' ? EntryKind.moved : _kindOf(row.text('kind'));
    final (account, toAccount) = switch ((kind, investment)) {
      (_, (final name, isIn: true)) => (from, name),
      (_, (final name, isIn: false)) => (name, to),
      (EntryKind.income, _) => (to ?? from, null),
      (EntryKind.moved, _) => (from, to),
      _ => (from ?? to, null),
    };
    final party = row.text('party');
    return Entry(
      id: id,
      kind: kind,
      day: row.dayOf('happened_at')!,
      name: party.isEmpty ? _nameless(row, toAccount, isBill: _cards.contains(row['to_account'])) : _nameOf(row),
      category: switch (kind) {
        EntryKind.income => 'Income',
        EntryKind.moved => 'Transfer',
        EntryKind.spent => _categoryOf[id] ?? _shops[party.toUpperCase()] ?? 'Not sorted',
      },
      amount: amount,
      paidBack: (row.amount('paid_back_minor') ?? 0).clamp(0, amount),
      account: account ?? 'Another account',
      toAccount: toAccount,
      note: row.text('note'),
      labels: row.list('tags'),
      foreign: row['currency'] == 'BDT' ? null : Foreign(row.text('currency'), row.amount('amount_minor')!),
      isRough: row.yes('taka_is_rough'),
      source: _sourceOf(row),
      messages: _messages[id] ?? const [],
      wasExpected: row.yes('was_expected'),
      interest: switch (label) {
        'interest' || 'halal_profit' => Interest.added,
        'interest_charged' => Interest.charged,
        'interest_given' => Interest.givenAway,
        _ => null,
      },
      fee: switch (label) {
        'yearly_fee' => Fee.yearly,
        'other_fee' => Fee.other,
        _ => null,
      },
      loan: Loan.values.asNameMap()[label],
      parts: kind == EntryKind.spent && label != 'lent' && label != 'borrowed' ? _partsOf[id] ?? const [] : const [],
    );
  }

  /// Cleaned here, where every entry comes in, so that no screen can show a message's capitals by mistake.
  /// A kind of income the person made goes by exactly the name they gave it.
  String _nameOf(Row row) {
    final party = row.text('party');
    return isTyped(row) || _ownKinds.contains(party) ? party : showName(party);
  }

  static EntryKind _kindOf(String kind) => switch (kind) {
    'spend' || 'transfer_out' => EntryKind.spent,
    'money_in' || 'transfer_in' || 'refund' => EntryKind.income,
    'cash_withdrawal' || 'card_payment' || 'transfer' => EntryKind.moved,
    _ => throw FormatException('An entry of an unknown kind', kind),
  };

  /// What to call an entry when no shop or person is named.
  static String _nameless(Row row, String? toAccount, {required bool isBill}) => switch ((
    row.text('kind'),
    row.textOrNull('label'),
  )) {
    (_, 'interest') => 'Bank interest',
    (_, 'halal_profit') => 'Halal profit',
    (_, 'interest_charged') => 'Card interest',
    (_, 'interest_given') => 'Interest given away',
    (_, 'salary') => 'Salary',
    ('cash_withdrawal', _) => 'Cash withdrawal',
    ('card_payment', _) => toAccount == null ? 'Card bill' : '$toAccount bill',
    // Taka moved into the same card's dollar part (CC20).
    ('transfer', _) when row['from_account'] != null && row['from_account'] == row['to_account'] => 'To dollar part',
    ('transfer', _) when isBill && toAccount != null => '$toAccount bill',
    ('transfer', _) => toAccount == null ? 'Move' : 'Move to $toAccount',
    ('transfer_out', _) => 'Bank transfer',
    ('refund', _) => 'Refund',
    ('money_in' || 'transfer_in', _) => 'Money in',
    _ => 'Payment',
  };

  EntrySource _sourceOf(Row row) {
    if (row.yes('already_counted')) return EntrySource.noMessage;
    if (isTyped(row)) return EntrySource.typed;
    final channels = _channels[row['id']] ?? const {};
    return switch ((channels.contains('email'), channels.contains('sms'))) {
      (true, true) => EntrySource.emailAndSms,
      (true, false) => EntrySource.email,
      (false, true) => EntrySource.sms,
      _ => EntrySource.noMessage,
    };
  }
}

/// Whether the person typed this entry, so its name stays exactly as they wrote it.
bool isTyped(Row row) => row['source'] == 'manual' && !row.yes('already_counted');

/// The name a bill shows. One that Sumbeam found was saved as its payments' messages write it, maybe in capitals.
/// Any other name was typed, and stays.
String Function(String) billNames(Tables tables) {
  final fromMessages = {
    for (final row in tables['shown_entries'])
      if (!isTyped(row)) row.text('party'),
  };
  return (name) => fromMessages.contains(name) ? showName(name) : name;
}
