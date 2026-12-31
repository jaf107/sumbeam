import 'account.dart';
import 'card_limit.dart';
import 'card_picture.dart';
import 'entry.dart';
import 'halal.dart';
import 'investment.dart';
import 'make_id.dart';
import 'my_money.dart';
import 'plan_changes.dart';
import 'question.dart';
import 'source.dart';

/// What an entry does to an account.
extension Movement on Entry {
  /// For a card this is what is owed, so money that goes in makes it smaller.
  int movementIn(Account account) {
    final (goesOut, comesIn) = switch (kind) {
      EntryKind.spent => (account.name == this.account, false),
      EntryKind.income => (false, account.name == this.account),
      EntryKind.moved => (account.name == this.account, account.name == toAccount),
    };
    final change = (comesIn ? amount : 0) - (goesOut ? amount : 0);
    return account.isCard ? -change : change;
  }
}

/// Everything a person can change. Each one gives back a new [MyMoney] and leaves the old one as it was,
/// which is what makes Undo so simple: just show the old one again.
extension Changes on MyMoney {
  /// Adds an entry and moves its money between the accounts it names.
  MyMoney withEntry(Entry entry) => withEntryOnly(entry)._moving(entry, 1);

  /// Adds an entry whose money is already in the amounts, such as spending found by counting cash.
  MyMoney withEntryOnly(Entry entry) => copyWith(entries: [...entries, entry]);

  /// Swaps an entry for a changed one. The amounts follow only for a typed entry:
  /// for the others, the bank's messages already said what is left.
  MyMoney withChanged(Entry old, Entry entry) {
    final swapped = copyWith(entries: [for (final e in entries) e.id == old.id ? entry : e]);
    return old.wasTyped ? swapped._moving(old, -1)._moving(entry, 1) : swapped;
  }

  MyMoney withoutEntry(Entry entry) {
    final left = copyWith(entries: [...entries.where((e) => e.id != entry.id)]);
    return entry.wasTyped ? left._moving(entry, -1) : left;
  }

  /// The bank's own messages already said what is left, so an answer never changes an account's amount.
  MyMoney withAnswer(String questionId, Answer answer) {
    final change = answer.change;
    final named = change == null ? null : entries.where((e) => e.id == change.entryId).firstOrNull;
    bool isMeant(Entry entry) =>
        entry.id == change!.entryId ||
        (change.isForShop && change.category != null && _isUnsortedAt(entry, named!.name));
    final more = {for (final c in answer.moreChanges) c.entryId: c};
    final before = [if (named != null) ...entries.where(isMeant), ...entries.where((e) => more.containsKey(e.id))];
    var next = copyWith(entries: [...entries, ...answer.adds]);
    // The gap's own account already shows the move. The other account doesn't yet.
    if (answer.countedIn case final counted?) {
      for (final entry in answer.adds) {
        next = next._moving(entry, 1, except: counted);
      }
    }
    if (answer.isMissing) {
      for (final entry in answer.adds) {
        next = next._moving(entry, 1);
      }
    }
    if (answer.stopsAsking) next = next._stopAsking(questionId, true);
    if (more.isNotEmpty) next = next.copyWith(entries: [for (final e in next.entries) more[e.id]?.appliedTo(e) ?? e]);
    if (change != null && named != null) {
      final after = {
        for (final entry in before)
          if (isMeant(entry)) entry.id: change.appliedTo(entry),
      };
      next = next.copyWith(entries: [for (final e in next.entries) after[e.id] ?? e]);
      if (change.isForShop && change.category != null) {
        for (final shop in {for (final entry in before) entry.name}) {
          next = next.remembering(shop, change.category!);
        }
      }
    }
    if (answer.settles case final name?) {
      next = next.withSettled(name, answer.adds.fold(0, (sum, entry) => sum + entry.amount));
    }
    if (answer.account case final account?) next = next.withAccount(account);
    final into = answer.sameAs == null ? null : accountCalled(answer.sameAs!);
    if (into != null) next = next.withMerged(next.accountCalled(answer.account!.name)!, into: into);
    final card = answer.billOf;
    final bill = card == null ? null : accountCalled(card)?.bill;
    if (card != null && answer.dueOn != null) next = next.withBillDue(card, answer.dueOn!);
    if (card != null && bill != null && answer.billAmount != null) {
      next = next.withTypedBill(card, answer.billAmount!, bill.dueOn);
    }
    if (answer.isIslamic case final isIslamic?) next = next.withIslamic(answer.adds.first.account, isIslamic);
    if (answer.opens case final card?) next = next.withClosed(card, null);
    final limit = answer.limitOf == null ? null : accountCalled(answer.limitOf!)?.limit;
    if (limit != null) {
      final chosen = limit.withChosen(answer.limitKind, null, taka: limit.taka, dollar: limit.dollar);
      next = next.withLimit(answer.limitOf!, chosen);
    }
    final given = GivenAnswer(
      answer,
      before: before,
      wasIslamic: answer.isIslamic == null ? null : isIslamic(answer.adds.first.account),
      bills: bills,
      expected: expected,
      investments: investments,
      bill: bill,
      into: into,
      closedOn: answer.opens == null ? null : accountCalled(answer.opens!)?.closedOn,
      limit: limit,
    );
    return next._answering(questionId, given);
  }

  /// Several answers at once, each given just as one by hand is, so a rebuild or a sync treats them the same.
  MyMoney withAnswers(Map<String, Answer> answers) =>
      answers.entries.fold(this, (money, one) => money.withAnswer(one.key, one.value));

  MyMoney withoutAnswer(String questionId) {
    final given = questions.firstWhere((q) => q.id == questionId).given!;
    final before = {for (final entry in given.before) entry.id: entry};
    final added = {for (final entry in given.answer.adds) entry.id};
    final hasSettled = given.answer.settles != null;
    final forgotten = {
      if (given.answer.change case final change? when change.isForShop && change.category != null)
        for (final entry in given.before) entry.name,
    };
    final left = copyWith(
      bills: hasSettled ? given.bills : null,
      expected: hasSettled ? given.expected : null,
      investments: hasSettled ? given.investments : null,
      entries: [
        for (final e in entries)
          if (!added.contains(e.id)) before[e.id] ?? e,
      ],
      learned: {
        for (final MapEntry(key: shop, value: category) in learned.entries)
          if (!forgotten.contains(shop)) shop: category,
      },
      accounts: [
        for (final a in accounts)
          if (a.name != given.answer.account?.name) a.name == given.into?.name ? given.into! : a,
      ],
    )._answering(questionId, null);
    var moved = given.answer.stopsAsking ? left._stopAsking(questionId, false) : left;
    if (given.answer.countedIn case final counted?) {
      for (final entry in given.answer.adds) {
        moved = moved._moving(entry, -1, except: counted);
      }
    }
    if (given.answer.isMissing) {
      for (final entry in given.answer.adds) {
        moved = moved._moving(entry, -1);
      }
    }
    final wasIslamic = given.wasIslamic;
    final withIslamic = wasIslamic == null ? moved : moved.withIslamic(given.answer.adds.first.account, wasIslamic);
    final (card, bill) = (given.answer.billOf, given.bill);
    final withBill = card == null || bill == null ? withIslamic : withIslamic._changing(card, (c) => c.withBill(bill));
    final opened = given.answer.opens;
    final withOpened = opened == null ? withBill : withBill.withClosed(opened, given.closedOn);
    final limit = given.limit;
    return limit == null ? withOpened : withOpened.withLimit(given.answer.limitOf!, limit);
  }

  /// Shops whose entries have no category yet, the biggest first.
  List<UnsortedShop> get unsortedShops {
    final byName = <String, List<Entry>>{};
    for (final entry in entries) {
      if (_isUnsortedAt(entry, entry.name)) byName.putIfAbsent(entry.name.toUpperCase(), () => []).add(entry);
    }
    return [for (final entries in byName.values) UnsortedShop(entries)]..sort((a, b) => b.amount.compareTo(a.amount));
  }

  static bool _isUnsortedAt(Entry entry, String shop) =>
      entry.kind == EntryKind.spent &&
      entry.loan == null &&
      entry.category == 'Not sorted' &&
      !entry.wasTyped &&
      entry.name.toUpperCase() == shop.toUpperCase();

  /// Gives each shop a category, for what is there and what still comes. Their questions are answered too.
  MyMoney withShopsSorted(Map<UnsortedShop, String> chosen) {
    var next = this;
    for (final MapEntry(key: shop, value: category) in chosen.entries) {
      final id = shopQuestion(shop.name);
      final change = EntryChange(shop.entries.first.id, category: category, isForShop: true);
      next = next.withAnswer(id, Answer(category, icon: iconOf(category), change: change).withCategory(category));
    }
    return next;
  }

  MyMoney withLabels(Entry entry, List<String> labels) => withChanged(entry, entry.copyWith(labels: labels));

  /// Gives several entries one category. Only spending has a category, so the others stay as they are.
  MyMoney withCategoryFor(Iterable<Entry> chosen, String category) {
    var next = this;
    for (final entry in chosen) {
      if (entry.kind == EntryKind.spent) next = next.withChanged(entry, entry.copyWith(category: category));
    }
    return next;
  }

  /// Puts a label on several entries, or takes it off each of them.
  MyMoney withLabelFor(Iterable<Entry> chosen, String label, {bool isOn = true}) {
    var next = this;
    for (final entry in chosen) {
      final labels = [...entry.labels.where((one) => one != label), if (isOn) label];
      next = next.withLabels(entry, labels);
    }
    return next;
  }

  MyMoney _answering(String questionId, GivenAnswer? given) =>
      copyWith(questions: [for (final q in questions) q.id == questionId ? q.answered(given) : q]);

  MyMoney withSource(SourceKind kind, SourceState state) => copyWith(
    sources: [
      for (final s in sources) s.kind == kind ? s.withState(state) : s,
      if (!sources.any((s) => s.kind == kind)) Source(kind: kind, state: state),
    ],
  );

  /// SMS works. An account the person already added gets the amount from it, so there is never a second one.
  MyMoney withSmsFrom(Account found) {
    final next = withSource(SourceKind.sms, SourceState.working);
    final amount = found.amount;
    if (accountCalled(found.name) == null) return next.withAccount(found);
    return next._changing(found.name, (a) => a.copyWith(amount: amount, updatedBy: UpdatedBy.sms));
  }

  MyMoney remembering(String shop, String category) => copyWith(learned: {...learned, shop: category});

  /// Takes money out of one account and puts it in another. A direction of -1 does the opposite.
  // ponytail: kept with the quiet banks, so no new column. A set of its own if more questions say "Stop asking".
  MyMoney _stopAsking(String questionId, bool isStopped) => copyWith(
    settings: settings.copyWith(
      notQuiet: isStopped ? {...settings.notQuiet, questionId} : ({...settings.notQuiet}..remove(questionId)),
    ),
  );

  MyMoney _moving(Entry entry, int direction, {String? except}) {
    int changeFor(Account account) => account.name == except ? 0 : entry.movementIn(account) * direction;

    return copyWith(
      accounts: [
        for (final account in accounts)
          if (account.amount case final had? when changeFor(account) != 0)
            account.copyWith(amount: had + changeFor(account))
          else
            account,
      ],
    );
  }

  /// The amount the person read in their bank's app, or counted.
  /// Changes how an account looks in every list.
  MyMoney withIcon(String name, {bool? isPlain, int? colour}) =>
      _changing(name, (a) => a.copyWith(hasPlainIcon: isPlain, iconColour: colour));

  MyMoney withAmount(String name, int amount) => _changing(
    name,
    (account) => account.kind == AccountKind.cash
        ? account.copyWith(amount: amount, countedOn: today)
        : account.copyWith(amount: amount, wasCorrected: account.amount != null),
  );

  /// Pays what is due on a card. It is a move between the person's own accounts, so it is never spending.
  MyMoney withCardPaid(Account card, {required String from}) {
    final amount = card.toPay == 0 ? card.amount! : card.toPay;
    final paid = withEntry(
      Entry(
        id: newId,
        kind: EntryKind.moved,
        day: today,
        name: '${card.name} bill',
        category: 'Transfer',
        amount: amount,
        account: from,
        toAccount: card.name,
      ),
    );
    return paid._changing(card.name, (card) => card.copyWith(bill: card.bill?.withPayment(amount)));
  }

  /// A bill the person typed in, because its file stayed locked.
  MyMoney withTypedBill(String card, int amount, DateTime dueOn) => _changing(
    card,
    (c) => c.withBill(
      CardBill(
        amount: amount,
        dueOn: dueOn,
        arrivedOn: c.lockedBillOn ?? c.bill?.arrivedOn ?? today,
        from: BillFrom.person,
      ),
    ),
  );

  /// The bill came by email without a due day, and the person gave one. It is the person's from now on.
  MyMoney withBillDue(String card, DateTime dueOn) => _changing(
    card,
    (c) => c.bill == null
        ? c
        : c.withBill(
            CardBill(
              amount: c.bill!.amount,
              minimum: c.bill!.minimum,
              dueOn: dueOn,
              arrivedOn: c.bill!.arrivedOn,
              paid: c.bill!.paid,
              from: BillFrom.person,
            ),
          ),
  );

  /// Closes a card on [day], or opens it again when that is null (CC23). Everything on it keeps counting.
  MyMoney withClosed(String card, DateTime? day) => _changing(card, (c) => c.closedOnDay(day));

  MyMoney withLimit(String card, CardLimit limit) => _changing(card, (c) => c.withLimit(limit));

  MyMoney withPicture(String card, CardPicture picture) => _changing(card, (c) => c.copyWith(picture: picture));

  MyMoney withBillSkipped(String card) => _changing(card, (c) => c.withBillSkipped());

  MyMoney withAccount(Account account) => copyWith(
    accounts: [
      ...accounts,
      account.key.isEmpty ? account.copyWith(key: makeId()) : account,
    ],
  );

  /// Gives an account another name or kind. Everything that names it follows.
  MyMoney withEdited(Account account, {required String name, required AccountKind kind}) => copyWith(
    accounts: [
      for (final a in accounts)
        if (a.name != account.name)
          a
        else
          a
              .ofKind(kind)
              .copyWith(
                name: name,
                key: a.mark,
                firstName: name != a.name && a.firstName.isEmpty ? a.name : a.firstName,
              ),
    ],
  )._calling(account.name, name);

  /// The two were one account all along. [into] keeps its name and kind, and gets the entries of [from].
  MyMoney withMerged(Account from, {required Account into}) {
    final isSameSort = from.isCard == into.isCard;
    final whole = into.copyWith(
      amount: into.amount ?? (isSameSort ? from.amount : null),
      updatedBy: into.isFromMessages ? into.updatedBy : from.updatedBy,
      merged: [...into.merged, from.asPart, ...from.merged],
      bill: into.bill ?? from.bill,
    );
    return copyWith(
      accounts: [
        for (final a in accounts)
          if (a.name != from.name)
            a.name != into.name
                ? a
                : into.fee == null && from.fee != null && into.isCard
                ? whole.withFee(from.fee)
                : whole,
      ],
    )._calling(from.name, into.name);
  }

  /// [part] is an account of its own again. Which entries are its own is worked out from its messages by the server.
  MyMoney withSeparated(Account whole, Account part) {
    final taken = {for (final a in accounts) a.name.toLowerCase()};
    final base = [part.name, ...part.endings].join(' ');
    var name = taken.contains(part.name.toLowerCase()) ? base : part.name;
    for (var i = 2; taken.contains(name.toLowerCase()); i++) {
      name = '$base $i';
    }
    return copyWith(
      accounts: [
        for (final a in accounts)
          if (a.name == whole.name) a.copyWith(merged: [...a.merged.where((m) => m.mark != part.mark)]) else a,
        part.copyWith(name: name),
      ],
    );
  }

  /// Everything that names the account [old] now names [name].
  MyMoney _calling(String old, String name) => old == name
      ? this
      : copyWith(
          accounts: [
            for (final a in accounts)
              if (a.fee case final fee? when fee.alsoCards.contains(old))
                a.withFee(
                  fee.copyWith(
                    alsoCards: {
                      for (final card in fee.alsoCards)
                        if (card != old) card else if (a.name != name) name,
                    },
                  ),
                )
              else
                a,
          ],
          entries: [for (final e in entries) e.calling(old, name)],
          expected: [for (final e in expected) e.into == old ? e.copyWith(into: name) : e],
          investments: [for (final i in investments) i.fromAccount == old ? i.payingInto(name) : i],
          // An answer that was given holds the old name too, so it can't be taken back any more.
          questions: [
            for (final q in questions)
              if (!q.isAnswered) q.calling(old, name),
          ],
        );

  /// Moves stay even when the entries go, because the other account still needs them. Interest given away has none.
  MyMoney withoutAccount(String name, {bool alsoItsEntries = false}) => copyWith(
    accounts: [...accounts.where((a) => a.name != name)],
    entries: alsoItsEntries
        ? [...entries.where((e) => e.account != name || (e.kind == EntryKind.moved && e.interest == null))]
        : entries,
  );

  /// Adds it, or swaps the one with the same name.
  /// A provident fund's months are worked out again at once, so its page is right before the next load.
  MyMoney withInvestment(Investment investment) {
    final one = investment.withMonthsAdded(entries, today);
    return copyWith(
      investments: [
        for (final old in investments) old.name == one.name ? one : old,
        if (!investments.any((i) => i.name == one.name)) one,
      ],
    );
  }

  MyMoney withoutInvestment(String name) => copyWith(investments: [...investments.where((i) => i.name != name)]);

  MyMoney _changing(String name, Account Function(Account) change) =>
      copyWith(accounts: [for (final account in accounts) account.name == name ? change(account) : account]);
}

/// The question that asks what a shop sells. The app asks it by itself, so the server doesn't know it.
String shopQuestion(String shop) => 'shop:${shop.toUpperCase()}';

/// A shop whose entries have no category yet.
class UnsortedShop {
  const UnsortedShop(this.entries);

  final List<Entry> entries;

  String get name => entries.first.name;
  String get shownName => entries.first.shownName;
  int get amount => entries.fold(0, (sum, entry) => sum + entry.amount);
}
