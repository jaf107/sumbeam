import '../money/account.dart';
import '../money/card_fee.dart';
import 'rows.dart';

/// Turns the account tables into the accounts the screens show.
class ReadAccounts {
  ReadAccounts(this._tables)
    : names = {for (final row in _tables['accounts']) row.text('id'): row.text('name')},
      _amounts = {for (final row in _tables['account_amounts']) row.text('account_id'): row};

  final Tables _tables;
  final Map<String, Row> _amounts;

  /// Removed accounts too, because their old entries still say where the money was.
  final Map<String, String> names;

  List<Account> get all => [
    for (final row in _tables['accounts'])
      if (row.text('status') == 'open') _account(row),
  ];

  Account _account(Row row) {
    final id = row.text('id');
    final amount = _amounts[id];
    final kind = switch (row.text('type')) {
      'card' => AccountKind.card,
      'wallet' => AccountKind.mobileWallet,
      'cash' => AccountKind.cash,
      _ => AccountKind.bank,
    };
    final bill = _latestBill(id);
    final isWaiting = bill != null && bill.amount('amount_minor') == null;
    return Account(
      name: row.text('name'),
      kind: kind,
      amount: amount?.amount('amount_minor'),
      updatedBy: _updatedBy(id),
      countedOn: kind == AccountKind.cash ? amount?.dayOf('typed_at') : null,
      wasCorrected: amount?.yes('was_corrected') ?? false,
      isIslamic: row.yes('islamic'),
      bill: bill == null || isWaiting ? null : _bill(id, bill),
      lockedBillOn: isWaiting && !bill.yes('skipped') ? bill.date('billed_on') : null,
      hasSkippedBill: bill?.yes('skipped') ?? false,
      fee: _fee(id),
      hasPlainIcon: row.yes('plain_icon'),
      iconColour: row['icon_colour'] as int?,
    );
  }

  /// Whichever told us about this account last.
  UpdatedBy _updatedBy(String account) {
    final entries = {
      for (final e in _tables['shown_entries'])
        if (e['from_account'] == account || e['to_account'] == account) e.text('id'),
    };
    final messages = [
      for (final row in _tables['entry_messages'])
        if (entries.contains(row['entry_id'])) row['messages']! as Row,
    ]..sort((a, b) => a.text('received_at').compareTo(b.text('received_at')));
    return messages.isEmpty
        ? UpdatedBy.you
        : messages.last.text('channel') == 'sms'
        ? UpdatedBy.sms
        : UpdatedBy.email;
  }

  /// The newest comes first in the table.
  Row? _latestBill(String card) =>
      _tables['card_bills'].where((b) => b['card_id'] == card && b['currency'] == 'BDT').firstOrNull;

  CardBill _bill(String card, Row row) {
    final arrivedOn = row.date('billed_on')!;
    return CardBill(
      amount: row.amount('amount_minor')!,
      minimum: row.amount('minimum_minor'),
      arrivedOn: arrivedOn,
      dueOn: row.date('due_on') ?? arrivedOn,
      paid: [
        for (final e in _tables['shown_entries'])
          if (e['to_account'] == card && !e.dayOf('happened_at')!.isBefore(arrivedOn)) e.amount('amount_minor')!,
      ].fold(0, (sum, paid) => sum + paid),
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
