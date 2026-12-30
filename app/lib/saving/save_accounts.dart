import '../loading/rows.dart';
import '../money/account.dart';
import '../money/card_fee.dart';
import '../money/changes.dart';
import '../money/entry.dart';
import '../money/make_id.dart';
import '../money/my_money.dart';
import 'change.dart';
import 'saved.dart';

/// Finds what changed in the accounts: the accounts themselves, their amounts, bills and fee rules.
class SaveAccounts {
  const SaveAccounts(this._before, this._after, this._saved, this._now);

  final MyMoney _before;
  final MyMoney _after;
  final Saved _saved;
  final String _now;

  /// New names and kinds, and accounts merged into others. Undo of either works the same way.
  List<Change> get edits {
    Map<String, (Account, Account)> mergedIn(MyMoney money) => {
      for (final account in money.accounts)
        for (final part in account.merged) part.mark: (part, account),
    };
    final (old, now) = (mergedIn(_before), mergedIn(_after));
    final marks = {for (final account in _before.accounts) account.mark: account};
    return [
      for (final MapEntry(key: mark, value: (part, into)) in now.entries)
        if (old[mark]?.$2.mark != into.mark)
          Change.put('accounts', {
            'id': _saved.merged(part, isNew: !_isKnown(part)),
            'status': 'merged',
            'status_at': _now,
            'merged_into': _saved.account(into.name),
            // An answer can add a card and merge it at once. Its digits must still lead its messages here.
            if (!_isKnown(part)) ..._newRow(part),
          }),
      for (final MapEntry(key: mark, value: (part, into)) in old.entries)
        if (!now.containsKey(mark))
          if (_after.accounts.where((a) => a.mark == mark).firstOrNull case final own?)
            Change.put('accounts', {
              'id': _saved.unmerged(part, own.name),
              'name': own.name,
              'status': 'open',
              'status_at': null,
              'merged_into': null,
            })
          // Undo of that answer.
          else if (_after.accountCalled(into.name) != null)
            Change.put('accounts', {'id': _saved.merged(part), 'status': 'removed', 'status_at': _now}),
      // A merged card's fee rule goes along.
      if (old.length != now.length)
        for (final account in _after.accounts)
          if (_before.accountCalled(account.name) case final was? when !identical(was.fee, account.fee))
            ..._fee(account),
      for (final account in _after.accounts)
        if (marks[account.mark] case final was? when was.name != account.name || was.kind != account.kind)
          ..._edited(was, account),
    ];
  }

  bool _isKnown(Account part) => _before.accounts.any((a) => a.parts.any((p) => p.mark == part.mark));

  Map<String, Object?> _newRow(Account account) => {
    'name': account.name,
    'type': _typeOf(account.kind),
    'islamic': account.isIslamic,
    if (account.messagesSay case final say?) ...{
      'tails': [if (say.tail.isNotEmpty) say.tail],
      // With digits to go by, the sender would claim the bank's other accounts too.
      'senders': [if (say.tail.isEmpty) say.sender],
    },
  };

  List<Change> _edited(Account was, Account account) {
    final id = was.name == account.name ? _saved.account(was.name) : _saved.renamed(was.name, account.name);
    final hasFlipped = was.isCard != account.isCard;
    return [
      Change.put('accounts', {
        'id': id,
        'name': account.name,
        'type': _typeOf(account.kind),
        'first_name': account.firstName.isEmpty ? null : account.firstName,
      }),
      // What was owed isn't what the person has. What the messages say is worked out again by the server.
      if (hasFlipped)
        if (account.amount case final amount? when !account.isFromMessages || account.wasCorrected)
          Change.add('balances', {
            'id': makeId(),
            'account_id': id,
            'amount_minor': amount,
            'confirmed_at': _now,
            'source': 'typed',
          })
        else
          for (final source in ['typed', 'worked_out']) Change.delete('balances', {'account_id': id, 'source': source}),
    ];
  }

  static String _typeOf(AccountKind kind) => switch (kind) {
    AccountKind.bank => 'bank',
    AccountKind.card => 'card',
    AccountKind.mobileWallet => 'wallet',
    AccountKind.cash => 'cash',
  };

  /// These come before the entries, which point at them.
  List<Change> get accounts => [
    for (final account in _after.accounts)
      if (_before.accountCalled(account.name) case final old?) ...[
        if (old.isIslamic != account.isIslamic)
          Change.put('accounts', {'id': _saved.account(account.name), 'islamic': account.isIslamic}),
        if (old.hasPlainIcon != account.hasPlainIcon || old.iconColour != account.iconColour)
          Change.put('accounts', {
            'id': _saved.account(account.name),
            'plain_icon': account.hasPlainIcon,
            'icon_colour': account.iconColour,
          }),
        if ((old.limit.chosenKind, old.limit.taka, old.limit.dollar) !=
            (account.limit.chosenKind, account.limit.taka, account.limit.dollar))
          Change.put('accounts', {
            'id': _saved.account(account.name),
            'limit_kind': account.limit.chosenKind?.name,
            'limit_minor': account.limit.taka,
            'dollar_limit_minor': account.limit.dollar,
          }),
        if (old.picture != account.picture)
          Change.put('accounts', {
            'id': _saved.account(account.name),
            'picture': account.picture.kind?.name,
            'picture_colour': account.picture.colour,
          }),
        if (old.closedOn != account.closedOn)
          Change.put('accounts', {
            'id': _saved.account(account.name),
            'status': account.isClosed ? 'closed' : 'open',
            'status_at': _closedAt(account.closedOn),
          }),
      ] else
        Change.put('accounts', {
          'id': _saved.account(account.name, key: account.key),
          ..._newRow(account),
          'status': 'open',
        }),
    for (final account in _before.accounts)
      if (_after.accountCalled(account.name) == null)
        Change.put('accounts', {'id': _saved.account(account.name), 'status': 'removed', 'status_at': _now}),
  ];

  /// Closed today means now, so a purchase from earlier today never asks if the card is open again. An earlier day
  /// starts at its midnight in Dhaka.
  String? _closedAt(DateTime? day) {
    if (day == null) return null;
    if (day == dhakaDay(DateTime.parse(_now))) return _now;
    return day.subtract(const Duration(hours: 6)).toIso8601String();
  }

  /// [added] are the new entries. The server adds those to the amount itself.
  List<Change> amounts(List<Entry> added) => [
    for (final account in _after.accounts)
      if (account.amount case final amount?)
        if (_sourceOf(account, _before.accountCalled(account.name), added) case final source?)
          Change.add('balances', {
            'id': makeId(),
            'account_id': _saved.account(account.name),
            'amount_minor': amount,
            'confirmed_at': _now,
            'source': source,
          }),
    // Undo after typing the first amount.
    for (final account in _after.accounts)
      if (account.amount == null && _before.accountCalled(account.name)?.amount != null)
        for (final source in ['typed', 'worked_out'])
          Change.delete('balances', {'account_id': _saved.account(account.name), 'source': source}),
  ];

  /// Null when the server can work the amount out without help.
  String? _sourceOf(Account account, Account? old, List<Entry> added) {
    if (old?.amount == null) return 'typed';
    if (account.updatedBy != old!.updatedBy) return null; // it came from the server just now
    if (account.countedOn != old.countedOn) return 'typed';
    final ids = {for (final entry in added) entry.id};
    int sum(Iterable<Entry> entries) =>
        entries.where((e) => e.wasTyped && !ids.contains(e.id)).fold(0, (sum, e) => sum + e.movementIn(account));
    final byNew = added.where((e) => e.wasTyped).fold(0, (sum, e) => sum + e.movementIn(account));
    final byOld = sum(_after.entries) - sum(_before.entries);
    final rest = account.amount! - old.amount! - byNew - byOld;
    // A move an answer explained was already counted on the other account, so the server can't add it here itself.
    int answered(Iterable<Entry> entries) =>
        entries.where((e) => e.source == EntrySource.noMessage).fold(0, (sum, e) => sum + e.movementIn(account));
    if (rest != 0 && rest == answered(_after.entries) - answered(_before.entries)) return 'worked_out';
    if (rest != 0) return account.wasCorrected || account.kind == AccountKind.cash ? 'typed' : 'worked_out';
    return byOld == 0 ? null : 'worked_out';
  }

  List<Change> get cards => [
    for (final account in _after.accounts)
      if (_before.accountCalled(account.name) case final old) ...[
        ..._bill(account, old),
        if (!identical(old?.fee, account.fee)) ..._fee(account),
      ],
    ..._leftOut,
  ];

  /// What was paid isn't saved, because the server adds that up from the entries.
  List<Change> _bill(Account account, Account? old) {
    final card = _saved.account(account.name);
    final bill = account.bill;
    final arrivedOn = bill?.arrivedOn ?? old?.lockedBillOn ?? old?.bill?.arrivedOn;
    final isTyped = bill != null && bill.from == BillFrom.person && !_isSame(bill, old?.bill);
    // Undo of a picked due day puts the email's bill back.
    final isUntyped = bill != null && bill.from == BillFrom.email && old?.bill?.from == BillFrom.person;
    final hasSkipped = account.hasSkippedBill != (old?.hasSkippedBill ?? false);
    final isLockedAgain = account.lockedBillOn != null && old?.lockedBillOn == null && old?.bill != null;
    return [
      if (isTyped || isUntyped || isLockedAgain || (hasSkipped && arrivedOn != null))
        Change.put('card_bills', {
          'card_id': card,
          'billed_on': dateText(account.lockedBillOn ?? arrivedOn),
          'currency': 'BDT',
          'amount_minor': bill?.amount,
          'minimum_minor': bill?.minimum,
          'due_on': bill?.isDueGuessed ?? false ? null : dateText(bill?.dueOn),
          'came_by': bill?.from == BillFrom.person ? 'person' : 'email',
          'skipped': account.hasSkippedBill,
        }),
    ];
  }

  static bool _isSame(CardBill a, CardBill? b) => a.amount == b?.amount && a.dueOn == b?.dueOn && a.from == b?.from;

  /// The rule is short, so it is written again as a whole.
  List<Change> _fee(Account account) {
    final card = _saved.account(account.name);
    final fee = account.fee;
    return [
      Change.delete('card_fee_rules', {'card_id': card}),
      Change.delete('card_fee_years', {'card_id': card}),
      if (fee != null) ...[
        if (fee.hasNoFee) Change.add('card_fee_rules', {'id': makeId(), 'card_id': card, 'target': 'no_fee'}),
        for (final (i, target) in fee.targets.indexed)
          Change.add('card_fee_rules', {
            'id': makeId(),
            'card_id': card,
            'position': i,
            'target': switch (target.by) {
              FeeCount.purchases => 'purchases',
              FeeCount.spending => 'amount',
              FeeCount.points => 'points',
            },
            'needed': target.needed,
            'count_correction': target.correction,
          }),
        Change.add('card_fee_years', {
          'id': makeId(),
          'card_id': card,
          'starts_on': dateText(fee.startsOn),
          'fee_minor': fee.fee,
          'status': fee.isWaived ? 'waived' : 'counting',
          'count_is_unsure': fee.isUnsure,
          'must_ask': fee.mustAsk,
          'points_used': fee.isRedeemed,
          'also_cards': [for (final name in fee.alsoCards) ?_saved.accountOrNull(name)],
          'charge_is_wrong': fee.isChargeWrong,
          'kept_charge': fee.keptCharge,
        }),
      ],
    ];
  }

  List<Change> get _leftOut {
    Set<String> of(MyMoney money) => {for (final account in money.accounts) ...?account.fee?.leftOut};
    final (old, now) = (of(_before), of(_after));
    return [
      for (final id in now.difference(old))
        Change.put('card_fee_choices', {'entry_id': _saved.entry(id), 'counts': false}),
      for (final id in old.difference(now)) Change.delete('card_fee_choices', {'entry_id': _saved.entry(id)}),
    ];
  }
}
