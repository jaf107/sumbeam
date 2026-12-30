import '../money/account.dart';
import '../money/card_fee.dart';
import '../money/card_limit.dart';
import '../money/card_picture.dart';
import '../money/monthly.dart';
import 'read_limit.dart';
import 'rows.dart';

/// Turns the account tables into the accounts the screens show.
class ReadAccounts {
  ReadAccounts(this._tables)
    : _rows = {for (final row in _tables['accounts']) row.text('id'): row},
      _amounts = {for (final row in _tables['account_amounts']) row.text('account_id'): row};

  final Tables _tables;
  final Map<String, Row> _rows;
  final Map<String, Row> _amounts;

  /// Removed accounts too, because their old entries still say where the money was.
  /// One that was merged goes by the name of the account it went into.
  late final names = {for (final id in _rows.keys) id: _rows[_whole(id)]!.text('name')};

  /// The account that [id] was merged into, or itself.
  String _whole(String id) {
    var whole = id;
    // As many steps as there are accounts, so that it always ends.
    for (var i = 0; i < _rows.length; i++) {
      whole = _rows[whole]?.textOrNull('merged_into') ?? whole;
    }
    return whole;
  }

  /// An account's own row, and those that were merged into it.
  List<Row> _parts(String account) => [
    _rows[account]!,
    for (final MapEntry(key: id, value: row) in _rows.entries)
      if (id != account && _whole(id) == account) row,
  ];

  /// Open accounts, and closed cards, whose entries keep counting.
  List<Account> get all => [
    for (final row in _tables['accounts'])
      if (const {'open', 'closed'}.contains(row.text('status'))) _account(row),
  ];

  static AccountKind _kindOf(Row row) => switch (row.text('type')) {
    'card' => AccountKind.card,
    'wallet' => AccountKind.mobileWallet,
    'cash' => AccountKind.cash,
    _ => AccountKind.bank,
  };

  Account _account(Row row) {
    final id = row.text('id');
    final amount = _amounts[id];
    final kind = _kindOf(row);
    final [own, ...merged] = _parts(id);
    final messages = _messagesAbout(id);
    final bill = _latestBill(id);
    final isWaiting = bill != null && bill.amount('amount_minor') == null;
    return Account(
      name: row.text('name'),
      key: id,
      firstName: row.textOrNull('first_name') ?? '',
      endings: own.list('tails'),
      merged: [for (final part in merged) _merged(part, messages)],
      found: _found(own, messages, isWhole: true),
      kind: kind,
      amount: amount?.amount('amount_minor'),
      updatedBy: _updatedBy(messages),
      countedOn: kind == AccountKind.cash ? amount?.dayOf('typed_at') : null,
      wasCorrected: amount?.yes('was_corrected') ?? false,
      isIslamic: row.yes('islamic'),
      bill: bill == null || isWaiting ? null : _bill(id, bill),
      lockedBillOn: isWaiting && !bill.yes('skipped') ? bill.date('billed_on') : null,
      hasSkippedBill: bill?.yes('skipped') ?? false,
      fee: _fee(id),
      hasPlainIcon: row.yes('plain_icon'),
      iconColour: row['icon_colour'] as int?,
      closedOn: row.text('status') == 'closed' ? row.dayOf('status_at') : null,
      limit: kind == AccountKind.card ? readLimit(row, _entriesOn(id)) : CardLimit.none,
      picture: CardPicture(
        kind: PictureKind.values.asNameMap()[row.textOrNull('picture')],
        colour: row['picture_colour'] as int? ?? 0,
      ),
    );
  }

  /// The entries on [account], with those on a card merged into it as if on itself.
  List<Row> _entriesOn(String account) => [
    for (final e in _tables['shown_entries'])
      if (e['deleted_at'] == null && (_isOn(account, e['from_account']) || _isOn(account, e['to_account'])))
        {
          ...e,
          if (_isOn(account, e['from_account'])) 'from_account': account,
          if (_isOn(account, e['to_account'])) 'to_account': account,
        },
  ];

  bool _isOn(String account, Object? id) => id is String && _whole(id) == account;

  /// One that is part of another account now.
  Account _merged(Row row, List<Row> messages) {
    final found = _found(row, messages);
    return Account(
      name: row.text('name'),
      key: row.text('id'),
      firstName: row.textOrNull('first_name') ?? '',
      endings: row.list('tails'),
      found: found,
      kind: _kindOf(row),
      amount: null,
      updatedBy: found.emails > 0
          ? UpdatedBy.email
          : found.sms > 0
          ? UpdatedBy.sms
          : UpdatedBy.you,
      isIslamic: row.yes('islamic'),
      hasPlainIcon: row.yes('plain_icon'),
      iconColour: row['icon_colour'] as int?,
    );
  }

  /// Rows of entry_messages for the entries on this account.
  List<Row> _messagesAbout(String account) {
    final entries = {
      for (final e in _tables['shown_entries'])
        if (_isOn(account, e['from_account']) || _isOn(account, e['to_account'])) e.text('id'),
    };
    return [
      for (final row in _tables['entry_messages'])
        if (entries.contains(row['entry_id'])) row,
    ];
  }

  /// Which of [messages] show the digits of this [part]. The rest, such as those without digits, count for the one the
  /// others were merged into.
  Found _found(Row part, List<Row> messages, {bool isWhole = false}) {
    bool shows(Row account, Row message) => account
        .list('tails')
        .any((own) => message.list('tails').any((seen) => seen.endsWith(own) || own.endsWith(seen)));
    final others = isWhole ? _parts(part.text('id')).skip(1) : const <Row>[];
    final about = [
      for (final row in messages)
        if (shows(part, row) || (isWhole && !others.any((other) => shows(other, row)))) row,
    ]..sort(latestMessageFirst);
    final sms = about.where((row) => (row['messages']! as Row).text('channel') == 'sms').length;
    return Found(
      emails: about.length - sms,
      sms: sms,
      messages: {for (final row in about) row.text('message_id')}.toList(),
    );
  }

  /// Whichever told us about this account last.
  static UpdatedBy _updatedBy(List<Row> about) {
    final messages = [for (final row in about) row['messages']! as Row]
      ..sort((a, b) => a.text('received_at').compareTo(b.text('received_at')));
    return messages.isEmpty
        ? UpdatedBy.you
        : messages.last.text('channel') == 'sms'
        ? UpdatedBy.sms
        : UpdatedBy.email;
  }

  /// The newest comes first in the table.
  Row? _latestBill(String card) =>
      _tables['card_bills'].where((b) => _isOn(card, b['card_id']) && b['currency'] == 'BDT').firstOrNull;

  /// A bill that doesn't say when it is due is due on the same day of the month as the card's last bill that did (CC4).
  DateTime? _sameDay(String card, DateTime arrivedOn) {
    final known = _tables['card_bills'].where((b) => _isOn(card, b['card_id']) && b['due_on'] != null).firstOrNull;
    return known == null ? null : nextMonthly(known.date('due_on')!.day, after: arrivedOn);
  }

  CardBill _bill(String card, Row row) {
    final arrivedOn = row.date('billed_on')!;
    return CardBill(
      amount: row.amount('amount_minor')!,
      minimum: row.amount('minimum_minor'),
      arrivedOn: arrivedOn,
      dueOn: row.date('due_on') ?? _sameDay(card, arrivedOn) ?? arrivedOn,
      paid: [
        for (final e in _tables['shown_entries'])
          if (_isOn(card, e['to_account']) && !e.dayOf('happened_at')!.isBefore(arrivedOn)) e.amount('amount_minor')!,
      ].fold(0, (sum, paid) => sum + paid),
      isDueGuessed: row['due_on'] == null,
      from: switch (row.text('came_by')) {
        'locked_file' => BillFrom.lockedFile,
        'person' => BillFrom.person,
        _ => BillFrom.email,
      },
    );
  }

  CardFee? _fee(String card) {
    bool isThis(Row row) => row['card_id'] == card;
    final rules = [..._tables['card_fee_rules'].where(isThis)];
    if (rules.isEmpty) return null;
    final year = _tables['card_fee_years'].where(isThis).firstOrNull ?? const <String, Object?>{};
    final targets = [
      for (final rule in rules)
        if (_countsOf[rule.text('target')] case final by?)
          FeeTarget(by, rule.amount('needed') ?? 0, correction: rule.amount('count_correction') ?? 0),
    ];
    return CardFee(
      target: targets.firstOrNull,
      second: targets.elementAtOrNull(1),
      startsOn: year.date('starts_on'),
      fee: year.amount('fee_minor'),
      isUnsure: year.yes('count_is_unsure'),
      mustAsk: year['must_ask'] as bool?,
      isWaived: year['status'] == 'waived',
      isRedeemed: year.yes('points_used'),
      alsoCards: {for (final id in year.list('also_cards')) ?names[id]},
      leftOut: {
        for (final choice in _tables['card_fee_choices'])
          if (!choice.yes('counts')) choice.text('entry_id'),
      },
      isChargeWrong: year.yes('charge_is_wrong'),
      keptCharge: year.textOrNull('kept_charge'),
    );
  }

  static const _countsOf = {'purchases': FeeCount.purchases, 'amount': FeeCount.spending, 'points': FeeCount.points};
}
