import '../look/icons.dart';
import '../look/tone.dart';
import '../money/account.dart';
import '../money/categories.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/question.dart';
import '../money/taka.dart';
import 'rows.dart';

/// A balance that changed between two messages, and no message says why.
class Gap {
  const Gap({required this.id, required this.account, required this.change, required this.after, required this.before});

  /// Of the question.
  final String id;
  final Account account;

  /// In poisha, below zero when money left.
  final int change;

  /// The two messages it happened between.
  final DateTime after;
  final DateTime before;

  int get amount => change.abs();
  bool get isOut => change < 0;
  DateTime get day => dhakaDay(before);

  /// "21 to 22 Dec"
  String get days {
    final (first, last) = (dhakaDay(after), day);
    if (first == last) return last.shortName;
    return first.month == last.month ? '${first.day} to ${last.shortName}' : '${first.shortName} to ${last.shortName}';
  }
}

/// Asks where money went or came from. There are four cases: another account has the same amount, a card went up,
/// money left, or money came in.
class AskAboutGap {
  const AskAboutGap(
    this._gap, {
    required this.accounts,
    required this.entries,
    required this.iconOf,
    required this.seen,
    required this.related,
    required this.around,
  });

  final Gap _gap;
  final List<Account> accounts;
  final List<Entry> entries;
  final AppIcon Function(Entry entry) iconOf;
  final Seen Function(Entry entry) seen;

  /// The same amount the other way on another account, if there is one.
  final Entry? related;

  /// What happened on this account just before and just after.
  final (Entry?, Entry?) around;

  Account get _account => _gap.account;
  String get _change => showChange(_gap.change);

  Question get question {
    if (related case final other?) return _account.isCard && !_gap.isOut ? _billPaid(other) : _moved(other);
    if (_account.isCard && !_gap.isOut) return _cardWentUp;
    return _gap.isOut ? _left : _cameIn;
  }

  Question _ask({
    required String title,
    required String short,
    required AppIcon icon,
    required Tone tone,
    String why = '',
    List<Seen> related = const [],
    bool isLikely = false,
    required List<Answer> answers,
  }) => Question(
    id: _gap.id,
    title: title,
    short: short,
    icon: icon,
    tone: tone,
    amount: _change,
    when: _gap.day.shortName,
    facts: [(AppIcon.calendar, _gap.days), (AppIcon.mail, 'No message')],
    why: why,
    related: related,
    seen: [
      if (around.$1 case final entry?) seen(entry),
      Seen.gap(_gap.days, _change),
      if (around.$2 case final entry?) seen(entry),
    ],
    seenName: 'Before and after',
    account: _account.name,
    accountNote: '${showTaka(_gap.amount)} not explained yet',
    waiting: _gap.amount,
    isLikely: isLikely,
    answers: answers,
  );

  Entry _found(EntryKind kind, {String name = '', String? from, String? to}) => Entry(
    id: 'answer-${_gap.id}',
    kind: kind,
    day: _gap.day,
    name: name,
    category: switch (kind) {
      EntryKind.income => 'Income',
      EntryKind.moved => 'Transfer',
      EntryKind.spent => 'Other',
    },
    amount: _gap.amount,
    account: from ?? _account.name,
    toAccount: to,
    source: EntrySource.noMessage,
  );

  /// The payment is there already, on the bank account. The answer only says that it went to the card.
  Question _billPaid(Entry payment) => _ask(
    title: 'Did you pay your card bill?',
    short: 'Card bill?',
    icon: AppIcon.bill,
    tone: Tone.moved,
    why: 'Same amount',
    related: [seen(payment)],
    isLikely: true,
    answers: [
      Answer(
        'Yes',
        tone: Tone.moved,
        effect: Effect.none,
        done: 'Card bill paid',
        change: EntryChange(
          payment.id,
          name: '${_account.name} bill',
          movedFrom: payment.account,
          movedTo: _account.name,
        ),
      ),
      Answer(
        'No, I spent it',
        icon: AppIcon.close,
        tone: Tone.spending,
        change: EntryChange(payment.id),
        needs: Needs.category,
      ),
    ],
  );

  Question _moved(Entry other) {
    // An entry that already is a move knows only the side its message was about.
    final otherAccount = other.kind == EntryKind.moved && _gap.isOut ? other.toAccount! : other.account;
    final (from, to) = _gap.isOut ? (_account.name, otherAccount) : (otherAccount, _account.name);
    return _ask(
      title: 'Did you move this ${_gap.isOut ? 'to' : 'from'} $otherAccount?',
      short: 'Moved to yourself?',
      icon: AppIcon.swap,
      tone: Tone.moved,
      why: 'Same amount',
      related: [seen(other)],
      isLikely: true,
      answers: [
        Answer(
          'Yes',
          tone: Tone.moved,
          effect: Effect.none,
          done: 'Moved, not ${_gap.isOut ? 'spent' : 'money in'}',
          change: EntryChange(other.id, name: 'Move to $to', movedFrom: from, movedTo: to),
        ),
        if (_gap.isOut)
          Answer(
            'No, I spent it',
            icon: AppIcon.close,
            tone: Tone.spending,
            effect: Effect.moreSpending,
            adds: [_found(EntryKind.spent, name: '${_account.name} payment')],
            needs: Needs.category,
          )
        else
          Answer(
            'No, money in',
            icon: AppIcon.close,
            tone: Tone.income,
            effect: Effect.moreIncome,
            adds: [_found(EntryKind.income, name: 'Money in')],
            needs: Needs.incomeKind,
          ),
      ],
    );
  }

  /// Never income: a card goes up when a shop gives money back or when its bill is paid.
  Question get _cardWentUp {
    final purchases = [
      for (final e in entries)
        if (e.kind == EntryKind.spent && e.account == _account.name && e.amount >= _gap.amount)
          if (!e.day.isAfter(_gap.day)) e,
    ]..sort(_likeliestFirst);
    return _ask(
      title: 'Your card went up. Why?',
      short: 'Card went up',
      icon: AppIcon.card,
      tone: Tone.moved,
      answers: [
        Answer(
          'Refund',
          icon: AppIcon.back,
          tone: Tone.moved,
          effect: Effect.lessSpending,
          asks: 'Which one came back?',
          needs: Needs.option,
          options: [
            for (final purchase in purchases.take(5))
              Answer(
                purchase.shownName,
                icon: iconOf(purchase),
                detail: purchase.day.shortName,
                amount: showTaka(purchase.amount),
                done: '${purchase.shownName}, now ${showTaka(purchase.amount - _gap.amount)}',
                change: EntryChange(purchase.id, paidBack: _gap.amount),
              ),
            const Answer('Not here', icon: AppIcon.other, done: 'Refund, left out of your totals'),
          ],
        ),
        const Answer('Bill paid', icon: AppIcon.bill, tone: Tone.moved, effect: Effect.none, done: 'Card bill paid'),
        const Answer('Other', icon: AppIcon.other, effect: Effect.none, done: 'Left out of your totals'),
      ],
    );
  }

  /// The same amount first, and then the newest.
  int _likeliestFirst(Entry a, Entry b) {
    final (isA, isB) = (a.amount == _gap.amount, b.amount == _gap.amount);
    return isA == isB ? b.day.compareTo(a.day) : (isA ? -1 : 1);
  }

  Question get _left {
    final spent = [_found(EntryKind.spent, name: '${_account.name} payment')];
    Answer spentOn(String category) => Answer(
      category,
      icon: iconForCategory(category),
      tone: Tone.spending,
      group: 'Spent',
      adds: spent,
    ).withCategory(category);
    return _ask(
      title: 'Where did it go?',
      short: 'Where did it go?',
      icon: _account.kind.icon,
      tone: Tone.spending,
      answers: [
        spentOn('Food'),
        spentOn('Shopping'),
        Answer('More', icon: AppIcon.other, tone: Tone.spending, group: 'Spent', adds: spent, needs: Needs.category),
        ..._otherAccounts,
      ],
    );
  }

  Question get _cameIn {
    final came = [_found(EntryKind.income, name: 'Money in')];
    final lastMonth = entries.where(_isLastMonths).lastOrNull;
    final kinds = {?lastMonth?.name, 'Salary', 'Gift'};
    return _ask(
      title: 'Where is it from?',
      short: 'Where is it from?',
      icon: _account.kind.icon,
      tone: Tone.income,
      why: lastMonth == null ? '' : 'Same as last month',
      related: [if (lastMonth != null) seen(lastMonth)],
      answers: [
        for (final kind in kinds.take(2))
          Answer(
            kind,
            icon: incomeKinds[kind] ?? AppIcon.person,
            tone: Tone.income,
            group: 'Money in',
            adds: came,
          ).withKind(kind),
        Answer('More', icon: AppIcon.other, tone: Tone.income, group: 'Money in', adds: came, needs: Needs.incomeKind),
        ..._otherAccounts,
      ],
    );
  }

  bool _isLastMonths(Entry entry) {
    final days = _gap.day.difference(entry.day).inDays;
    return entry.kind == EntryKind.income &&
        entry.account == _account.name &&
        entry.amount == _gap.amount &&
        entry.name != 'Money in' &&
        days > 20 &&
        days < 40;
  }

  /// Where the money may have moved to or come from. Money never comes from a card this way.
  List<Answer> get _otherAccounts {
    const order = [AccountKind.cash, AccountKind.mobileWallet, AccountKind.bank, AccountKind.card];
    final others = [
      for (final kind in order)
        for (final account in accounts)
          if (account.kind == kind && account.name != _account.name && (_gap.isOut || !account.isCard)) account,
    ];
    final (shown, rest) = others.length > 3 ? (others.take(2), others.skip(2)) : (others, const <Account>[]);
    return [
      for (final account in shown) _movedBetween(account),
      if (rest.isNotEmpty)
        Answer(
          'More',
          icon: AppIcon.other,
          tone: Tone.moved,
          group: 'Moved',
          asks: _gap.isOut ? 'To which account?' : 'From which account?',
          needs: Needs.option,
          options: [for (final account in rest) _movedBetween(account)],
        ),
    ];
  }

  Answer _movedBetween(Account other) {
    final (from, to) = _gap.isOut ? (_account.name, other.name) : (other.name, _account.name);
    return Answer(
      other.name,
      icon: other.kind.icon,
      tone: Tone.moved,
      group: 'Moved',
      done: 'Moved ${_gap.isOut ? 'to' : 'from'} ${other.name}',
      countedIn: _account.name,
      adds: [_found(EntryKind.moved, name: 'Move to $to', from: from, to: to)],
    );
  }
}
