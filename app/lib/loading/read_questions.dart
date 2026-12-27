import '../look/icons.dart';
import '../money/account.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/question.dart';
import '../money/taka.dart';
import 'rows.dart';

/// Turns what the server isn't sure about into questions for the Inbox.
class ReadQuestions {
  ReadQuestions(this._tables, List<Entry> entries, this._names, this._accounts) : _entries = entries {
    final byId = {for (final entry in entries) entry.id: entry};
    for (final row in _tables['shown_entries']) {
      if ((row.textOrNull('key'), byId[row['id']]) case (final key?, final entry?)) _byKey[key] = entry;
      if (row['kind'] == 'refund') _refunds.add(row.text('id'));
    }
  }

  /// More at once would only put people off. The next ones come when these are answered.
  static const _mostShops = 5;

  final Tables _tables;
  final List<Entry> _entries;

  /// Names by id.
  final Map<String, String> _names;
  final List<Account> _accounts;

  /// How many new accounts would get each name. Two cards from one bank do, for example.
  late final _sameName = () {
    final count = <String, int>{};
    for (final row in _tables['questions']) {
      if (row.text('type') != 'new_account') continue;
      final name = (row['detail']! as Row).text('name').toLowerCase();
      count[name] = (count[name] ?? 0) + 1;
    }
    return count;
  }();

  late final _taken = {for (final name in _names.values) name.toLowerCase()};

  /// The server's questions name an entry by its first message, because that never changes.
  final _byKey = <String, Entry>{};

  /// Ids of the entries that are a shop giving money back.
  final _refunds = <String>{};

  /// A question about something the app can't show, such as foreign money without its cost, waits.
  List<Question> get all {
    final asked = [for (final row in _tables['questions']) ?_question(row)];
    final held = {
      for (final question in asked)
        for (final entry in question.holds) entry.id,
    };
    return [...asked, ..._unknownShops(held)];
  }

  Question? _question(Row row) {
    final id = row.text('id');
    final detail = row['detail']! as Row;
    final about = [for (final key in detail.list('entries')) ?_byKey[key]];
    final isWhole = about.length == detail.list('entries').length;
    return switch (row.text('type')) {
      'possible_duplicate' when isWhole => _duplicate(id, about),
      'possible_transfer' when isWhole => _transfer(id, about.first, about.sublist(1)),
      'possible_reversal' when isWhole => _reversal(id, about),
      'check_reading' when isWhole => _check(id, about.single),
      'possible_payback' => _payback(id, detail),
      'missing_money' when detail['currency'] == 'BDT' => _missing(id, detail),
      'unclear' => _unclear(id, detail),
      'new_account' => _newAccount(id, detail),
      _ => null,
    };
  }

  Question _duplicate(String id, List<Entry> twice) {
    final second = twice.last;
    final amount = showTaka(second.amount);
    return Question(
      id: id,
      title: '$amount twice at ${second.name}',
      detail: '${second.account}, ${second.day.longName}, with no balance to check',
      waiting: second.amount,
      holds: [second],
      seen: [...twice.map(_seen)],
      answers: [
        Answer('Two payments', done: 'Kept as two entries', adds: [second]),
        const Answer('Just one', done: 'Merged into one'),
      ],
    );
  }

  Question _transfer(String id, Entry out, List<Entry> arrivals) {
    final into = arrivals.first;
    final others = arrivals.sublist(1);
    return Question(
      id: id,
      title: 'Did you move ${showTaka(out.amount)} to yourself?',
      detail: '${out.account} to ${into.account}, ${out.day.longName}',
      isLikely: others.isEmpty,
      waiting: out.amount,
      holds: [out, ...arrivals],
      seen: [_seen(out), ...arrivals.map(_seen)],
      answers: [
        Answer(
          'Yes, transfer',
          done: 'Moved, not spent',
          adds: [
            out.copyWith(
              kind: EntryKind.moved,
              name: 'Move to ${into.account}',
              category: 'Transfer',
              toAccount: into.account,
            ),
            ...others,
          ],
        ),
        Answer('No', adds: [out, ...arrivals], needs: Needs.category),
      ],
    );
  }

  Question _reversal(String id, List<Entry> charges) {
    final sum = charges.fold(0, (sum, e) => sum + e.amount);
    final first = charges.first;
    return Question(
      id: id,
      title: charges.length == 1
          ? 'Did the ${showTaka(sum)} ${first.name} payment fail?'
          : 'Did these ${charges.length} payments fail?',
      detail: 'The money came back to ${first.account}',
      isLikely: true,
      waiting: sum,
      holds: charges,
      seen: [...charges.map(_seen)],
      answers: [
        const Answer('Yes, remove', done: 'Removed, not spending'),
        Answer('No, I paid', done: 'Counted as spending', adds: charges),
      ],
    );
  }

  Question _check(String id, Entry entry) => Question(
    id: id,
    title: 'Is this right?',
    detail: '${showTaka(entry.amount)} on ${entry.account}, ${entry.day.longName}. The message wasn’t clear.',
    waiting: entry.amount,
    holds: [entry],
    seen: [_seen(entry)],
    answers: [
      Answer('Yes', done: 'Added', adds: [entry]),
      const Answer('Not a payment', done: 'Ignored'),
    ],
  );

  Question? _payback(String id, Row detail) {
    final share = _byKey[detail['entry']];
    // Two fit beside "No". The likeliest purchase is the latest.
    final purchases = [for (final key in detail.list('purchases')) ?_byKey[key]].reversed.take(2);
    if (share == null || purchases.isEmpty) return null;
    final only = purchases.length == 1;
    final isRefund = _refunds.contains(share.id);
    final (what, yes) = isRefund ? ('A refund for', 'Yes, take it off') : ('Their share of', 'Yes, their share');
    return Question(
      id: id,
      title: isRefund ? '${showTaka(share.amount)} was refunded' : 'Someone sent ${showTaka(share.amount)}',
      detail: only ? '$what ${purchases.first.name}, ${purchases.first.day.longName}?' : '$what which one?',
      isLikely: isRefund && only,
      waiting: share.amount,
      holds: [share],
      seen: [_seen(share), ...purchases.map(_seen)],
      answers: [
        for (final purchase in purchases)
          Answer(
            only ? yes : purchase.name,
            done: 'Taken off ${purchase.name}',
            change: EntryChange(purchase.id, paidBack: share.amount),
          ),
        Answer('No, money in', done: 'Counted as money in', adds: [share]),
      ],
    );
  }

  Question? _missing(String id, Row detail) {
    final account = _names[detail['account']];
    if (account == null) return null;
    final change = detail.amount('minor')!;
    final amount = change.abs();
    final [after, before] = [
      for (final end in ['after', 'before'])
        dhakaDay(DateTime.fromMillisecondsSinceEpoch(detail.amount(end)!, isUtc: true)),
    ];
    Entry found(EntryKind kind) => Entry(
      id: 'answer-$id',
      kind: kind,
      day: before,
      name: kind == EntryKind.income ? 'Money in' : '$account payment',
      category: kind == EntryKind.income ? 'Income' : 'Other',
      amount: amount,
      account: account,
      source: EntrySource.noMessage,
    );
    final isOut = change < 0;
    final spent = [found(EntryKind.spent)];
    return Question(
      id: id,
      title: '${showTaka(amount)} ${isOut ? 'left' : 'came into'} $account',
      detail: after == before
          ? 'No message, ${before.longName}'
          : 'No message, ${after.longName} to ${before.longName}',
      waiting: amount,
      account: account,
      accountNote: '${showTaka(amount)} not explained yet',
      seen: [
        Seen(
          AppIcon.wallet,
          account,
          'The balance ${isOut ? 'dropped' : 'rose'} with nothing to explain it',
          showTaka(amount),
        ),
      ],
      answers: isOut
          ? [
              Answer('Shopping', adds: spent).withCategory('Shopping'),
              Answer('Food', adds: spent).withCategory('Food'),
              Answer('Other', adds: spent, needs: Needs.category),
            ]
          : [
              Answer('Money in', done: 'Counted as money in', adds: [found(EntryKind.income)]),
              const Answer('Leave it out', done: 'Not counted as income'),
            ],
    );
  }

  Question _unclear(String id, Row detail) {
    final isSms = detail['channel'] == 'sms';
    final from = _names[detail['account']] ?? detail.text('sender');
    final account = _names[detail['account']];
    final on = detail.dayOf('at')!;
    return Question(
      id: id,
      title: 'How much was this payment?',
      detail: '$from ${isSms ? 'SMS' : 'email'}, ${on.longName}. Not clear.',
      waiting: null,
      seen: [Seen(isSms ? AppIcon.message : AppIcon.mail, from, on.longName, 'Unclear')],
      answers: [
        Answer(
          'Type the amount',
          needs: Needs.amount,
          adds: [
            Entry(
              id: 'answer-$id',
              kind: EntryKind.spent,
              day: on,
              name: '$from payment',
              category: 'Not sorted',
              amount: 0,
              // Cash is what everyone has. The person can change it on the entry.
              account: account ?? _accounts.firstOrNull?.name ?? 'Cash',
              source: EntrySource.noMessage,
            ),
          ],
        ),
        const Answer('Not a payment', done: 'Ignored'),
      ],
    );
  }

  Question _newAccount(String id, Row detail) {
    final tail = detail.text('tail');
    final isCard = detail.yes('isCard');
    final messages = detail.amount('messages') ?? 0;
    final name = _freeName(detail.text('name'), tail);
    final isSms = !detail.text('sender').contains('@');
    return Question(
      id: id,
      title: 'Is this ${isCard ? 'card' : 'account'} yours?',
      detail: '$name${tail.isEmpty ? '' : ', ending in $tail'}',
      seen: [
        Seen(
          isSms ? AppIcon.message : AppIcon.mail,
          detail.text('sender'),
          '$messages ${messages == 1 ? 'message' : 'messages'} in the last 90 days',
        ),
      ],
      answers: [
        Answer(
          'Yes, add it',
          done: 'Added to your accounts',
          account: Account(
            name: name,
            kind: isCard
                ? AccountKind.card
                : isSms && tail.isEmpty
                ? AccountKind.mobileWallet
                : AccountKind.bank,
            amount: null,
            updatedBy: isSms ? UpdatedBy.sms : UpdatedBy.email,
            endings: [if (tail.isNotEmpty) tail],
            found: isSms ? Found(sms: messages) : Found(emails: messages),
            messagesSay: MessagesSay(tail: tail, sender: detail.text('sender')),
          ),
        ),
        const Answer('Not mine', done: 'Its messages are left out'),
      ],
    );
  }

  /// Two accounts can't share a name. Each gets its last digits too, so the person can tell them apart.
  String _freeName(String name, String tail) {
    final isShared = _taken.contains(name.toLowerCase()) || (_sameName[name.toLowerCase()] ?? 0) > 1;
    var free = isShared && tail.isNotEmpty ? '$name $tail' : name;
    for (var i = 2; _taken.contains(free.toLowerCase()); i++) {
      free = '$name $i';
    }
    _taken.add(free.toLowerCase());
    return free;
  }

  /// Asked once for each shop, the biggest amounts first.
  List<Question> _unknownShops(Set<String> held) {
    final askedBefore = {for (final row in _tables['shops']) row.text('name')};
    final unsorted = [
      for (final e in _entries)
        if (e.kind == EntryKind.spent && e.category == 'Not sorted' && !e.wasTyped && !held.contains(e.id))
          if (!askedBefore.contains(e.name.toUpperCase())) e,
    ]..sort((a, b) => b.amount.compareTo(a.amount));
    final byShop = <String, Entry>{};
    for (final entry in unsorted) {
      byShop.putIfAbsent(entry.name.toUpperCase(), () => entry);
    }
    return [
      for (final entry in byShop.values.take(_mostShops))
        Question(
          id: 'shop:${entry.name.toUpperCase()}',
          title: 'What is ${entry.name}?',
          detail: '${showTaka(entry.amount)} on your ${entry.account}, already counted',
          seen: [_seen(entry)],
          answers: [
            for (final category in ['Food', 'Shopping'])
              Answer(category, change: EntryChange(entry.id)).withCategory(category),
            Answer('Other', change: EntryChange(entry.id), needs: Needs.category),
          ],
        ),
    ];
  }

  Seen _seen(Entry entry) {
    final icon = entry.source == EntrySource.sms ? AppIcon.message : AppIcon.mail;
    return Seen(icon, entry.name, '${entry.account}, ${entry.day.longName}', showTaka(entry.amount));
  }
}
