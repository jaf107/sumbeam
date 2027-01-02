import '../look/icons.dart';
import '../look/tone.dart';
import '../money/account.dart';
import '../money/categories.dart';
import '../money/changes.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/loans.dart';
import '../money/question.dart';
import '../money/setup_left.dart';
import '../money/split.dart';
import '../money/taka.dart';
import 'ask_about_gap.dart';
import 'limit_gap_question.dart';
import 'limit_question.dart';
import 'read_settings.dart';
import 'rows.dart';
import 'shop_answers.dart';
import 'statement_questions.dart';

/// Turns what the server isn't sure about into questions for the Inbox.
class ReadQuestions {
  ReadQuestions(this._tables, List<Entry> entries, this._names, this._accounts) : _entries = entries {
    final byId = {for (final entry in entries) entry.id: entry};
    for (final row in _tables['shown_entries']) {
      final entry = byId[row['id']];
      if (entry == null) continue;
      if (row.textOrNull('key') case final key?) _byKey[key] = entry;
      if (row['kind'] == 'refund') _refunds.add(entry.id);
      _momentOf[entry.id] = DateTime.parse(row.text('happened_at'));
    }
  }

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

  late final _statements = StatementQuestions(_accounts, _names, _byKey);

  /// The server's questions name an entry by its first message, because that never changes.
  final _byKey = <String, Entry>{};

  /// When each entry happened, by its id. The entries themselves only know the day.
  final _momentOf = <String, DateTime>{};

  /// Entries the person said were no loan's return. `SaveEntries` writes this label for them.
  late final _newMoney = {
    for (final row in _tables['shown_entries'])
      if (row.list('changed').contains('label') && row['label'] == 'other') row.text('id'),
  };

  /// Money in the person gave a kind, such as Salary or Gift, on its page. The kind is saved as the entry's name.
  late final _withKind = () {
    final kinds = {...incomeKinds.keys, ...readSettings(_tables).ownIncomeKinds};
    return {
      for (final row in _tables['shown_entries'])
        if (row.list('changed').contains('party') && kinds.contains(row['party'])) row.text('id'),
    };
  }();

  /// Ids of the entries that are a shop giving money back.
  final _refunds = <String>{};

  /// A question about something the app can't show, such as foreign money without its cost, waits.
  List<Question> get all {
    final asked = [for (final row in _tables['questions']) ?_question(row)];
    Set<String> heldBy(List<Question> questions) => {
      for (final question in questions)
        for (final entry in question.holds) entry.id,
    };
    final wasHeld = heldBy(asked);
    final paybacks = paybackQuestions(
      [..._entries.where((e) => !wasHeld.contains(e.id))],
      decided: _newMoney,
      notOffice: _withKind,
    );
    return [
      ...asked,
      ...paybacks,
      ...partsQuestions(_entries),
      ..._unknownShops({...wasHeld, ...heldBy(paybacks)}),
      ..._limitGaps,
    ];
  }

  /// A card whose limit, what it owes and its bank's amount left don't add up (CC24), unless the person said
  /// "Stop asking" to this gap.
  List<Question> get _limitGaps {
    final stopped = readSettings(_tables).notQuiet;
    return [
      for (final card in _accounts.where((a) => a.isCard))
        if (limitGapQuestion(card, entries: _entries, accounts: _accounts, iconOf: _iconOf) case final question?)
          if (!stopped.contains(question.id)) question,
    ];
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
      'check_reading' when isWhole => switch (detail.textOrNull('paidInBy')) {
        final name? => _paidIn(id, about.single, name),
        _ => _check(id, about.single),
      },
      'possible_payback' => _payback(id, detail),
      'shared_payment' => _shared(id, detail),
      'missing_money' when detail['currency'] == 'BDT' => _missing(id, detail),
      'unclear' => _unclear(id, detail),
      'new_account' => _newAccount(id, detail),
      'bill_due' => _billDue(id, detail),
      'statement_line' ||
      'statement_amount' ||
      'statement_entry' ||
      'bill_differs' => _statements.build(id, row.text('type'), detail),
      'card_closed' => _cardClosed(id, detail),
      'limit_kind' => _limitKind(id, detail),
      'same_shop' => _sameShop(id, detail),
      _ => null,
    };
  }

  Question _duplicate(String id, List<Entry> twice) {
    final second = twice.last;
    return Question(
      id: id,
      title: 'Did you pay ${second.shownName} twice?',
      short: 'Paid twice?',
      icon: AppIcon.list,
      tone: Tone.spending,
      amount: showChange(-second.amount),
      when: second.day.shortName,
      facts: [_time(second), (_iconOf(second), second.shownName)],
      account: second.account,
      waiting: second.amount,
      holds: [second],
      seen: [...twice.map(_seen)],
      answers: [
        Answer(
          'Two payments',
          icon: AppIcon.list,
          tone: Tone.spending,
          effect: Effect.moreSpending,
          done: 'Kept as two entries',
          adds: [second],
        ),
        const Answer('Just one', icon: AppIcon.check, effect: Effect.none, done: 'Merged into one'),
      ],
    );
  }

  Question _transfer(String id, Entry out, List<Entry> arrivals) {
    final into = arrivals.first;
    final others = arrivals.sublist(1);
    return Question(
      id: id,
      title: 'Did you move this to yourself?',
      short: 'Moved to yourself?',
      icon: AppIcon.swap,
      tone: Tone.moved,
      amount: showTaka(out.amount),
      when: out.day.shortName,
      facts: [_time(out), (AppIcon.swap, 'To ${into.account}')],
      account: out.account,
      isLikely: others.isEmpty,
      waiting: out.amount,
      holds: [out, ...arrivals],
      why: 'Same amount',
      related: [...arrivals.map(_seen)],
      seen: [_seen(out), ...arrivals.map(_seen)],
      answers: [
        Answer(
          'Yes',
          tone: Tone.moved,
          effect: Effect.none,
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
        Answer(
          'No, I paid',
          icon: AppIcon.close,
          tone: Tone.spending,
          effect: Effect.moreSpending,
          adds: [out, ...arrivals],
          needs: Needs.category,
        ),
      ],
    );
  }

  Question _reversal(String id, List<Entry> charges) {
    final sum = charges.fold(0, (sum, e) => sum + e.amount);
    final first = charges.first;
    return Question(
      id: id,
      title: charges.length == 1 ? 'Did this payment fail?' : 'Did these ${charges.length} payments fail?',
      short: charges.length == 1 ? '${first.shownName} failed?' : '${charges.length} payments failed?',
      icon: AppIcon.back,
      tone: Tone.spending,
      amount: showChange(-sum),
      when: first.day.shortName,
      facts: [_time(first), (AppIcon.back, 'The money came back')],
      account: first.account,
      isLikely: true,
      waiting: sum,
      holds: charges,
      seen: [...charges.map(_seen)],
      answers: [
        const Answer(
          'Yes, it failed',
          icon: AppIcon.back,
          tone: Tone.moved,
          effect: Effect.none,
          done: 'Removed, not spending',
        ),
        Answer(
          'No, I paid',
          icon: AppIcon.close,
          tone: Tone.spending,
          effect: Effect.moreSpending,
          done: 'Counted as spending',
          adds: charges,
        ),
      ],
    );
  }

  Question _check(String id, Entry entry) {
    final isIncome = entry.kind == EntryKind.income;
    // No bank writes about cash, so this comes from a receipt.
    final isCash =
        entry.kind == EntryKind.spent && _accounts.any((a) => a.name == entry.account && a.kind == AccountKind.cash);
    final guessed = isCash && entry.category == 'Not sorted' ? guessCategory(entry.name) : null;
    return Question(
      id: id,
      title: isCash ? 'Did you pay this in cash?' : 'Is this right?',
      short: entry.shownName,
      icon: AppIcon.help,
      tone: _toneOf(entry),
      amount: _signed(entry),
      when: entry.day.shortName,
      facts: [_time(entry), (_iconOf(entry), entry.shownName)],
      account: entry.account,
      waiting: entry.amount,
      holds: [entry],
      seen: [_seen(entry)],
      answers: [
        Answer(
          'Yes',
          tone: _toneOf(entry),
          effect: switch (entry.kind) {
            EntryKind.moved => Effect.none,
            _ => isIncome ? Effect.moreIncome : Effect.moreSpending,
          },
          done: 'Added',
          adds: [guessed == null ? entry : entry.copyWith(category: guessed)],
        ),
        Answer(isCash ? 'No' : 'Not a payment', icon: AppIcon.close, effect: Effect.none, done: 'Ignored'),
      ],
    );
  }

  /// Cash paid into an account under a name. It counts as the person's own cash until they say otherwise.
  Question _paidIn(String id, Entry moved, String name) {
    final into = moved.toAccount ?? moved.account;
    return Question(
      id: id,
      title: 'Who paid in this cash?',
      short: name,
      icon: AppIcon.help,
      tone: Tone.moved,
      amount: showTaka(moved.amount),
      when: moved.day.shortName,
      facts: [_time(moved), (AppIcon.swap, 'To $into')],
      account: into,
      waiting: moved.amount,
      holds: [moved],
      seen: [_seen(moved)],
      answers: [
        Answer('Me, from my cash', tone: Tone.moved, effect: Effect.none, done: 'Moved, not income', adds: [moved]),
        Answer(
          'Someone else',
          icon: AppIcon.close,
          tone: Tone.income,
          effect: Effect.moreIncome,
          done: 'Money in from $name',
          adds: [
            Entry(
              id: moved.id,
              kind: EntryKind.income,
              day: moved.day,
              name: name,
              category: 'Income',
              amount: moved.wholeAmount,
              account: into,
              note: moved.note,
              source: moved.source,
              messages: moved.messages,
            ),
          ],
        ),
      ],
    );
  }

  /// Someone sent money, or a shop gave some back. It may belong to something the person paid before.
  Question? _payback(String id, Row detail) {
    final share = _byKey[detail['entry']];
    // Two fit beside "No". The likeliest purchase is the latest.
    final purchases = [for (final key in detail.list('purchases')) ?_byKey[key]].reversed.take(2);
    if (share == null || purchases.isEmpty) return null;
    final only = purchases.length == 1 ? purchases.first : null;
    final isRefund = _refunds.contains(share.id);
    final isWhole = purchases.any((p) => p.amount == share.amount);
    final who = _isNamed(share) ? share.shownName : 'someone';
    Answer takeOff(Entry purchase, String name, AppIcon icon) {
      final left = showTaka((purchase.amount - share.amount).clamp(0, purchase.amount));
      return Answer(
        name,
        icon: icon,
        tone: Tone.moved,
        effect: Effect.lessSpending,
        // Three tiles leave no room for more than the arrow line.
        result: only == null ? '' : 'Purchase becomes $left',
        done: '${purchase.shownName}, now $left',
        change: EntryChange(purchase.id, paidBack: share.amount),
      );
    }

    return Question(
      id: id,
      title: switch ((isRefund, only)) {
        (true, final one?) => 'Did ${one.shownName} give this back?',
        (true, null) => 'Which one came back?',
        (false, final one?) =>
          isWhole
              ? 'Is $who paying you back for ${one.shownName}?'
              : 'Is $who paying you back for part of ${one.shownName}?',
        (false, null) => 'What is $who paying you back for?',
      },
      short: only == null ? 'What is it for?' : 'For ${only.shownName}?',
      icon: isRefund ? AppIcon.back : (only == null ? AppIcon.person : _iconOf(only)),
      tone: Tone.income,
      amount: showChange(share.amount),
      when: share.day.shortName,
      facts: [
        _time(share),
        (isRefund ? AppIcon.shopping : AppIcon.person, _isNamed(share) ? share.shownName : 'Someone'),
      ],
      account: share.account,
      isLikely: isRefund && only != null,
      waiting: share.amount,
      holds: [share],
      why: isWhole ? 'Same amount' : 'Just before it',
      relatedName: 'You paid',
      related: [...purchases.map(_seen)],
      seen: [...purchases.toList().reversed.map(_seen), _seen(share)],
      answers: [
        for (final purchase in purchases)
          only == null
              ? takeOff(purchase, purchase.shownName, _iconOf(purchase))
              : takeOff(purchase, isRefund ? 'Yes' : 'Yes, paid back', AppIcon.check),
        Answer(
          isRefund ? 'No' : 'No, new money',
          icon: AppIcon.close,
          tone: Tone.income,
          effect: Effect.moreIncome,
          result: '${showChange(share.amount)} income',
          done: 'Money in, ${showChange(share.amount)}',
          adds: [share],
        ),
      ],
    );
  }

  /// Several people sent money that adds up to a part of one bill.
  Question? _shared(String id, Row detail) {
    final purchase = _byKey[detail['purchase']];
    final parts = [for (final key in detail.list('parts')) ?_byKey[key]];
    if (purchase == null || parts.length < 2) return null;
    final sum = parts.fold(0, (sum, part) => sum + part.amount);
    final (first, last) = (parts.first.day, parts.last.day);
    final days = first == last ? last.shortName : '${first.day}–${last.shortName}';
    return Question(
      id: id,
      title: 'Is this their share?',
      short: 'Shared ${purchase.shownName}?',
      icon: AppIcon.people,
      tone: Tone.income,
      amount: showChange(sum),
      when: last.shortName,
      facts: [
        (AppIcon.calendar, first.month == last.month ? days : '${first.shortName} to ${last.shortName}'),
        (AppIcon.people, '${parts.length} payments'),
      ],
      account: parts.last.account,
      waiting: sum,
      holds: parts,
      why: 'Adds up',
      related: [_seen(purchase)],
      parts: parts,
      partsOf: purchase.amount,
      seen: [_seen(purchase), ...parts.map(_seen)],
      answers: [
        Answer(
          'Yes',
          tone: Tone.moved,
          effect: Effect.lessSpending,
          done: '${purchase.shownName}, now ${showTaka((purchase.amount - sum).clamp(0, purchase.amount))}',
          change: EntryChange(purchase.id, paidBack: sum),
        ),
        Answer(
          'No',
          icon: AppIcon.close,
          tone: Tone.income,
          effect: Effect.moreIncome,
          done: 'Money in, ${showChange(sum)}',
          adds: parts,
        ),
      ],
    );
  }

  /// A balance changed and no message says why.
  Question? _missing(String id, Row detail) {
    final account = _accounts.where((a) => a.name == _names[detail['account']]).firstOrNull;
    if (account == null) return null;
    final gap = Gap(
      id: id,
      account: account,
      change: detail.amount('minor')!,
      after: _moment(detail, 'after'),
      before: _moment(detail, 'before'),
    );
    final related = [for (final key in detail.list('related')) ?_byKey[key]].firstOrNull;
    return AskAboutGap(
      gap,
      accounts: _accounts,
      entries: _entries,
      iconOf: _iconOf,
      seen: _seen,
      related: related,
      around: _around(account.name, gap.after, gap.before),
    ).question;
  }

  static DateTime _moment(Row row, String column) =>
      DateTime.fromMillisecondsSinceEpoch(row.amount(column)!, isUtc: true);

  /// The entries on this account just before and just after, which help the person remember.
  (Entry?, Entry?) _around(String account, DateTime after, DateTime before) {
    const nearly = Duration(minutes: 2);
    final own = [
      for (final e in _entries)
        if ((e.account == account || e.toAccount == account) && _momentOf.containsKey(e.id)) e,
    ]..sort((a, b) => _momentOf[a.id]!.compareTo(_momentOf[b.id]!));
    final earlier = own.where((e) => _momentOf[e.id]!.isBefore(after.add(nearly))).lastOrNull;
    final later = own.where((e) => e != earlier && _momentOf[e.id]!.isAfter(before.subtract(nearly))).firstOrNull;
    return (earlier, later);
  }

  Question _unclear(String id, Row detail) {
    final isSms = detail['channel'] == 'sms';
    final account = _names[detail['account']];
    final from = account ?? detail.text('sender');
    final on = detail.dayOf('at')!;
    return Question(
      id: id,
      title: 'How much was this payment?',
      short: 'How much was it?',
      icon: isSms ? AppIcon.message : AppIcon.mail,
      when: on.shortName,
      facts: [
        (AppIcon.calendar, on.shortName),
        (isSms ? AppIcon.message : AppIcon.mail, isSms ? 'SMS, not clear' : 'Email, not clear'),
      ],
      detail: '$from ${isSms ? 'SMS' : 'email'}, ${on.longName}. Not clear.',
      account: from,
      waiting: null,
      answers: [
        Answer(
          'Type it',
          icon: AppIcon.note,
          tone: Tone.spending,
          effect: Effect.moreSpending,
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
        const Answer('Not a payment', icon: AppIcon.close, effect: Effect.none, done: 'Ignored'),
      ],
    );
  }

  /// Asked once for a card whose bills never say when they are due. A bill the person typed already says it.
  Question? _billDue(String id, Row detail) {
    final card = _accounts.where((a) => a.name == _names[detail['card']]).firstOrNull;
    final bill = card?.bill;
    final hasDay = _tables['card_bills'].any((b) => b['card_id'] == detail['card'] && b['due_on'] != null);
    if (card == null || bill == null || hasDay) return null;
    return Question(
      id: id,
      title: 'When is your ${card.name} bill due?',
      short: 'Due day?',
      icon: AppIcon.card,
      tone: Tone.spending,
      amount: showTaka(bill.amount),
      when: bill.arrivedOn.shortName,
      facts: const [(AppIcon.mail, 'Bill from your bank’s email')],
      account: card.name,
      answers: [
        Answer('Pick the day', needs: Needs.dueDay, billOf: card.name, done: 'Next bills use the same day'),
        const Answer('Not sure', done: 'The bill shows its own day'),
      ],
    );
  }

  /// A purchase on a card the person closed (CC23). It counts either way, so nothing is held.
  Question? _cardClosed(String id, Row detail) {
    final card = _accounts.where((a) => a.name == _names[detail['account']]).firstOrNull;
    final entry = _byKey[detail['entry']];
    if (card == null || !card.isClosed || entry == null) return null;
    return Question(
      id: id,
      title: 'Is this card open again?',
      short: 'Open again?',
      icon: AppIcon.card,
      tone: Tone.spending,
      amount: showTaka(entry.amount),
      when: entry.day.shortName,
      facts: [(_iconOf(entry), entry.shownName), (AppIcon.calendar, entry.day.longName)],
      account: card.name,
      answers: [
        Answer('Yes, open again', effect: Effect.none, opens: card.name, done: 'Open again'),
        const Answer('No, still closed', icon: AppIcon.close, effect: Effect.none, done: 'Still closed'),
      ],
    );
  }

  /// Shop names that are only close (C31). Neither answer changes money, so nothing is held.
  Question _sameShop(String id, Row detail) {
    final names = (detail['names']! as List).cast<Row>();
    final keep = showName(detail.text('keep'));
    return Question(
      id: id,
      title: 'Are these one shop?',
      short: 'One shop?',
      when: '${showName(names.first.text('name'))} and ${names.length - 1} more',
      icon: AppIcon.shopping,
      relatedName: '',
      related: [
        for (final n in names)
          Seen(
            AppIcon.shopping,
            showName(n.text('name')),
            '${n.amount('payments')} ${n.amount('payments') == 1 ? 'payment' : 'payments'} · '
            '${n.amount('payments') == 1 ? '' : 'last '}${dhakaDay(DateTime.parse(n.text('last'))).shortName}',
          ),
      ],
      answers: [
        Answer('Same shop', icon: AppIcon.same, effect: Effect.none, done: 'Now $keep', joinsShops: true),
        const Answer('Different shops', icon: AppIcon.close, effect: Effect.none, done: 'Kept apart', joinsShops: true),
      ],
    );
  }

  Question? _limitKind(String id, Row detail) {
    final card = _accounts.where((a) => a.name == _names[detail['account']]).firstOrNull;
    final entry = _byKey[detail['entry']];
    return card == null || entry == null ? null : limitQuestion(id, card, entry, _iconOf(entry));
  }

  Question _newAccount(String id, Row detail) {
    final tail = detail.text('tail');
    final isCard = detail.yes('isCard');
    final messages = detail.amount('messages') ?? 0;
    final name = _freeName(detail.text('name'), tail);
    final isSms = !detail.text('sender').contains('@');
    final account = Account(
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
    );
    // Cards the same sender writes about. A new number can be the same card, so the person says which.
    final names = {for (final id in detail.list('sameSender')) ?_names[id]};
    final sameSender = [
      for (final a in _accounts)
        if (a.isCard && names.contains(a.name)) a,
    ].take(3);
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
        Answer('Yes, add it', done: 'Added to your accounts', account: account),
        for (final card in sameSender)
          Answer(
            'Same card as ${card.name}${card.endings.isEmpty ? '' : ', ••${card.endings.first}'}',
            icon: AppIcon.same,
            done: 'Joined with ${card.name}',
            account: account,
            sameAs: card.name,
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

  /// Asked once for each shop, the biggest amounts first. Many go to "Pick categories" instead.
  List<Question> _unknownShops(Set<String> held) {
    final askedBefore = {for (final row in _tables['shops']) row.text('name')};
    final unsorted = [
      for (final e in _entries)
        if (e.kind == EntryKind.spent &&
            e.loan == null &&
            e.category == 'Not sorted' &&
            !e.wasTyped &&
            !held.contains(e.id))
          if (!askedBefore.contains(e.name.toUpperCase())) e,
    ]..sort((a, b) => b.amount.compareTo(a.amount));
    final byShop = <String, Entry>{};
    for (final entry in unsorted) {
      byShop.putIfAbsent(entry.name.toUpperCase(), () => entry);
    }
    if (byShop.length > fewShops) return const [];
    return [for (final entry in byShop.values) _unknownShop(entry)];
  }

  Question _unknownShop(Entry entry) => Question(
    id: shopQuestion(entry.name),
    title: 'What was ${entry.shownName}?',
    short: entry.shownName,
    icon: entry.toAccount == null ? AppIcon.shopping : AppIcon.swap,
    tone: Tone.spending,
    amount: showChange(-entry.amount),
    when: entry.day.shortName,
    facts: [
      _time(entry),
      if (entry.foreign case final foreign?) (AppIcon.cash, '${foreign.text}${entry.isRough ? ', about' : ''}'),
    ],
    account: entry.account,
    seenName: entry.foreign == null ? 'What happened' : 'How it was worked out',
    seen: entry.foreign == null
        ? const []
        : [
            Seen(AppIcon.cash, 'Paid', entry.day.shortName, entry.foreign!.text),
            Seen(
              AppIcon.wallet,
              'Cost you',
              entry.isRough ? 'Final after the bill' : 'Final',
              '${entry.isRough ? 'About ' : ''}${showTaka(entry.amount)}',
              Tone.spending,
              entry.id,
            ),
          ],
    answers: shopAnswers(entry.id, guessed: guessCategory(entry.name)),
  );

  Seen _seen(Entry entry) => Seen(
    _iconOf(entry),
    entry.shownName,
    [entry.day.shortName, ?_clock(entry)].join(', '),
    _signed(entry),
    _toneOf(entry),
    entry.id,
  );

  (AppIcon, String) _time(Entry entry) => (AppIcon.calendar, [entry.day.shortName, ?_clock(entry)].join(', '));

  String? _clock(Entry entry) => switch (_momentOf[entry.id]) {
    final moment? => dhakaClock(moment),
    null => null,
  };

  /// A message that names nobody leaves an entry called "Money in".
  static bool _isNamed(Entry entry) => !const {'Money in', 'Refund'}.contains(entry.name);

  static AppIcon _iconOf(Entry entry) => switch (entry.kind) {
    EntryKind.spent => entry.category == 'Not sorted' ? AppIcon.shopping : iconForCategory(entry.category),
    EntryKind.income => incomeKinds[entry.name] ?? AppIcon.person,
    EntryKind.moved => AppIcon.swap,
  };

  static Tone _toneOf(Entry entry) => switch (entry.kind) {
    EntryKind.spent => Tone.spending,
    EntryKind.income => Tone.income,
    EntryKind.moved => Tone.moved,
  };

  static String _signed(Entry entry) => switch (entry.kind) {
    EntryKind.spent => showChange(-entry.amount),
    EntryKind.income => showChange(entry.amount),
    EntryKind.moved => showTaka(entry.amount),
  };
}
