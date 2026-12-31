import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/loading/load_tables.dart';
import 'package:sumbeam/loading/read_money.dart';
import 'package:sumbeam/loading/rows.dart';
import 'package:sumbeam/look/icons.dart';
import 'package:sumbeam/look/looks.dart' hide Part;
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/money/card_fee.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/expected.dart';
import 'package:sumbeam/money/fee_year.dart';
import 'package:sumbeam/money/halal.dart';
import 'package:sumbeam/money/investment.dart';
import 'package:sumbeam/money/loans.dart';
import 'package:sumbeam/money/monthly_bill.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/money/plan_changes.dart';
import 'package:sumbeam/money/source.dart';
import 'package:sumbeam/saving/changes_between.dart';
import 'package:sumbeam/saving/saved.dart';
import 'package:sumbeam/server/server_calls.dart';
import 'package:sumbeam/settings/settings.dart';

import 'small_supabase.dart';

/// Saves changes to the real tables and loads them again. Whatever comes back must be what the screens showed.
///
/// `dev/small_supabase.ts` in the main folder runs those tables on this machine.
void main() {
  late SmallSupabase supabase;
  late ServerCalls calls;
  late Saved saved;
  late MyMoney money;
  final today = day(2026, 12, 25);

  Future<void> load() async {
    final tables = await loadTables(calls);
    money = readMoney(tables, today: today);
    saved = Saved.from(tables, money);
  }

  /// Saves without loading, the way it goes while someone uses the app.
  Future<void> change(MyMoney next) async {
    final changes = changesBetween(money, next, saved, now: DateTime.now());
    await calls.post('/rest/v1/rpc/save_changes', {'changes': changes});
    money = next;
  }

  setUp(() async {
    supabase = await SmallSupabase.start();
    calls = supabase.calls();
    await load();
    await change(
      money
          .withAccount(const Account(name: 'Cash', kind: AccountKind.cash, amount: null))
          .withAccount(const Account(name: 'Bank', kind: AccountKind.bank, amount: 1000000))
          .withAccount(const Account(name: 'Card', kind: AccountKind.card, amount: 300000)),
    );
  });
  tearDown(() => supabase.stop());

  Entry entry(String name, {EntryKind kind = EntryKind.spent, int amount = 50000, String from = 'Bank', String? to}) =>
      Entry(
        id: money.newId,
        kind: kind,
        day: today,
        name: name,
        category: switch (kind) {
          EntryKind.spent => 'Food',
          EntryKind.income => 'Income',
          EntryKind.moved => 'Transfer',
        },
        amount: amount,
        account: from,
        toAccount: to,
        note: 'A note',
      );

  Map<String, int?> amounts() => {for (final a in money.accounts) a.name: a.amount};

  /// Loads again and checks that nothing the person sees is different.
  Future<MyMoney> expectSameAfterLoading() async {
    final shown = money;
    String line(Entry e) => [
      e.id, e.kind, e.day, e.name, e.category, e.wholeAmount, e.paidBack, e.account, e.toAccount, e.note, //
      e.source, e.interest, e.fee, e.wasExpected, e.labels, e.foreign?.text, e.isRough, e.loan, //
      [for (final p in e.parts) '${p.category} ${p.amount} ${p.goesWith}'],
    ].join(' | ');
    final (before, known) = (amounts(), saved);
    await load();
    expect({...money.entries.map(line)}, {...shown.entries.map(line)});
    expect(amounts(), before);
    final loaded = money;
    // Someone who is using the app hasn't loaded anything.
    (money, saved) = (shown, known);
    return loaded;
  }

  /// What the server has, without forgetting what the person can still undo.
  Future<MyMoney> loadedNow() async => readMoney(await loadTables(calls), today: today);

  test('a loan and a part payback come back the same, and the amounts move once', () async {
    await change(money.withEntry(entry('Sample Friend')));
    await change(money.withEntry(entry('Sample Friend', kind: EntryKind.income, amount: 20000)));
    Entry named(EntryKind kind) => money.entries.firstWhere((e) => e.kind == kind);
    await change(money.withLoan(named(EntryKind.spent), Loan.lent));
    await change(money.withPayback(named(EntryKind.spent), named(EntryKind.income)));
    expect((money.owedToYou, amounts()['Bank']), (30000, 970000));
    final loaded = await expectSameAfterLoading();
    expect(loaded.owedToYou, 30000);
    expect(loaded.counted, isEmpty);
  });

  test('new entries of every kind come back the same, and so do the amounts', () async {
    await change(money.withEntry(entry('Shop')));
    await change(money.withEntry(entry('Pay', kind: EntryKind.income)));
    await change(money.withEntry(entry('Card bill', kind: EntryKind.moved, to: 'Card')));
    await change(money.withEntry(entry('Coffee', from: 'Card')));
    expect(amounts(), {'Cash': null, 'Bank': 950000, 'Card': 300000});
    await expectSameAfterLoading();
  });

  test('changing, deleting and Undo come back the same', () async {
    final (first, second) = (entry('Shop'), entry('Other shop'));
    await change(money.withEntry(first));
    await change(money.withEntry(second));
    await load();
    final changed = first.copyWith(
      amount: 70000,
      category: 'Pets',
      name: 'Vet',
      day: day(2026, 12, 20),
      account: 'Card',
    );
    await change(money.withChanged(money.entries.firstWhere((e) => e.id == first.id), changed));
    await expectSameAfterLoading();
    final before = money;
    await change(money.withoutEntry(money.entries.firstWhere((e) => e.id == second.id)));
    await expectSameAfterLoading();
    await change(before);
    await expectSameAfterLoading();
    expect(money.entries, hasLength(2));
  });

  test('an amount typed over another one is kept, and counting cash says when', () async {
    await change(money.withAmount('Cash', 42000));
    await change(money.withAmount('Bank', 900000));
    expect((await expectSameAfterLoading()).accountCalled('Cash')!.countedOn, dhakaDay(DateTime.now()));
    // Found by counting, so the amount has it already.
    await change(money.withEntryOnly(entry('Cash spending', from: 'Cash').copyWith(source: EntrySource.noMessage)));
    await expectSameAfterLoading();
    expect(amounts()['Cash'], 42000);
  });

  test('settings, own categories and what a shop is come back', () async {
    await change(
      money
          .copyWith(
            settings: money.settings.copyWith(
              look: LookName.bold,
              lightOrDark: LightOrDark.dark,
              ownColours: {LookName.bold: const Hues(main: 10, income: 20, spending: 30)},
              ownCategories: ['Pets'],
              ownIncomeKinds: ['Tuition'],
              ownLabels: ['Trip'],
              ownIcons: {'Pets': AppIcon.shopping, 'Trip': AppIcon.pin},
              notices: {NoticeAbout.week},
              interestIs: InterestIs.givenAway,
              asksWorth: false,
              inboxFilters: {InboxFilter.large},
              logoColours: LogoColours.chosen,
            ),
          )
          .withSource(SourceKind.sms, SourceState.notSetUp)
          .notMonthly('Gym')
          .withEntry(entry('Shop'))
          .remembering('Shop', 'Pets'),
    );
    await load();
    final settings = money.settings;
    expect((settings.look, settings.lightOrDark, settings.isHalal), (LookName.bold, LightOrDark.dark, true));
    expect((settings.ownColours[LookName.bold]!.spending, settings.asksWorth), (30, false));
    expect((settings.notices.single, settings.notMonthly.single), (NoticeAbout.week, 'Gym'));
    expect((settings.inboxFilters.single, settings.logoColours), (InboxFilter.large, LogoColours.chosen));
    expect(settings.ownCategories, ['Pets']);
    expect((settings.ownIncomeKinds.single, settings.ownLabels.single), ('Tuition', 'Trip'));
    expect(settings.ownIcons, {'Pets': AppIcon.shopping, 'Trip': AppIcon.pin});
    expect(money.learned, {'Shop': 'Pets'});
    expect(money.sourceOf(SourceKind.sms).state, SourceState.notSetUp);
  });

  test('how an account looks comes back, and Undo too', () async {
    final before = money;
    await change(money.withIcon('Bank', colour: 3).withIcon('Card', isPlain: true));
    await load();
    expect(money.accountCalled('Bank')!.iconColour, 3);
    expect(
      [
        for (final a in money.accounts)
          if (a.hasPlainIcon) a.name,
      ],
      ['Card'],
    );
    await change(before);
    await load();
    expect(money.accounts.any((a) => a.iconColour != null || a.hasPlainIcon), isFalse);
  });

  test('bills, a salary that arrives and "not yet" come back', () async {
    await change(
      money
          .withBill(MonthlyBill(name: 'House rent', amount: 1800000, date: 31, doneUntil: day(2026, 12, 1)))
          .withSalary(
            Expected(
              name: Expected.salary,
              amount: 9500000,
              when: When(day(2026, 12, 20)),
              everyMonth: true,
              date: 20,
              into: 'Bank',
            ),
          ),
    );
    await change(money.notYet(money.expected.single));
    await load();
    expect(money.asksAgainOn, {'Salary': day(2027, 1, 1)});
    await change(money.withBill(money.bills.single.done('Already paid')));
    await change(money.withArrived(money.expected.single, 9500000));
    await expectSameAfterLoading();
    expect((money.bills.single.isDone(today), money.bills.single.date), (true, 31));
    expect((money.expected.single.when!.day, money.settings.hasSaidSalary), (day(2027, 1, 20), true));
    expect(money.entries.single.wasExpected, isTrue);
    await change(money.withoutBill('House rent').withSalary(null));
    await load();
    expect([...money.bills, ...money.expected], isEmpty);
  });

  test('an investment comes back at every stage, and Undo takes the worth back', () async {
    await change(money.withInvestment(const Investment(name: 'Farm', kind: InvestmentKind.hasEnd, putIn: 4000000)));
    Investment farm() => money.investments.single;
    await change(money.withInvestment(farm().withEnd(endsOn: day(2027, 2, 28), isRough: true, expected: 4600000)));
    final before = money;
    await change(money.withInvestment(farm().withWorth(4100000, today)));
    await load();
    expect((farm().worth, farm().endIsRough, farm().expected), (4100000, true, 4600000));
    await change(before);
    await load();
    expect(farm().worth, isNull);
    await change(money.withPayout(farm(), 1000000, into: 'Bank', isAll: false));
    await load();
    expect((farm().putIn, farm().partsBack, farm().isFinished), (3000000, 1000000, false));
    await change(money.withPayout(farm(), 3500000, into: 'Bank'));
    await expectSameAfterLoading();
    expect((farm().putIn, farm().paidOut, farm().gain), (4000000, 4500000, 500000));
    expect(amounts()['Bank'], 5500000);
  });

  test('a card’s fee rule and a typed bill come back', () async {
    await change(money.withEntry(entry('Coffee', from: 'Card')));
    final coffee = money.entries.single.id;
    final fee = CardFee(
      target: const FeeTarget(FeeCount.purchases, 24, correction: 6),
      second: const FeeTarget(FeeCount.spending, 15000000),
      startsOn: day(2026, 6, 30),
      fee: 300000,
      mustAsk: false,
      leftOut: {coffee},
    );
    await change(money.withFee('Card', fee).withTypedBill('Card', 250000, day(2027, 1, 5)));
    await load();
    final card = money.accountCalled('Card')!;
    expect((card.fee!.target!.correction, card.fee!.second!.needed, card.fee!.mustAsk), (6, 15000000, false));
    expect((card.fee!.leftOut.single, card.bill!.amount, card.bill!.from), (coffee, 250000, BillFrom.person));
    await change(money.withFee('Card', null));
    await load();
    expect(money.accountCalled('Card')!.fee, isNull);
  });

  test('a removed account stays away with its entries, and Undo brings both back', () async {
    await change(money.withEntry(entry('Coffee', from: 'Card')));
    final before = money;
    await change(money.withoutAccount('Card', alsoItsEntries: true));
    await expectSameAfterLoading();
    expect(money.accountCalled('Card'), isNull);
    await change(before);
    await expectSameAfterLoading();
    expect(money.entries, hasLength(1));
  });

  test('another name for an account comes back everywhere, and so does the old one', () async {
    await change(money.withEntry(entry('Shop')));
    await change(
      money.withSalary(const Expected(name: Expected.salary, amount: 100, everyMonth: true, date: 20, into: 'Bank')),
    );
    await load();
    final before = money;
    await change(money.withEdited(money.accountCalled('Bank')!, name: 'Savings', kind: AccountKind.bank));
    await expectSameAfterLoading();
    expect((money.entries.single.account, money.expected.single.into), ('Savings', 'Savings'));
    // Only the account itself changed. Nothing says the person corrected the entry.
    expect(await supabase.sql("select 1 as one from public.corrections where changed <> '{}'"), isEmpty);
    await change(money.withEntry(entry('Later', from: 'Savings')));
    await expectSameAfterLoading();
    await change(before);
    await load();
    expect(money.accountCalled('Bank')!.amount, isNotNull);
  });

  test('a card that turns out to be a debit card is no longer money owed, and Undo owes it again', () async {
    await load();
    final before = money;
    await change(money.withEdited(money.accountCalled('Card')!, name: 'Card', kind: AccountKind.bank));
    await expectSameAfterLoading();
    expect((money.accountCalled('Card')!.isCard, amounts()['Card']), (false, null));
    await change(before);
    await expectSameAfterLoading();
    expect(amounts()['Card'], 300000);
  });

  test('two accounts merge into one with every entry and amount, and Undo parts them', () async {
    await change(money.withAccount(const Account(name: 'Bank again', kind: AccountKind.bank, amount: null)));
    await change(money.withEntry(entry('Shop')));
    await change(money.withEntry(entry('Other shop', from: 'Bank again')));
    await load();
    final before = money;
    await change(money.withMerged(money.accountCalled('Bank again')!, into: money.accountCalled('Bank')!));
    final merged = await loadedNow();
    expect(merged.accounts.map((a) => a.name), isNot(contains('Bank again')));
    expect(merged.entries.map((e) => e.account), ['Bank', 'Bank']);
    expect(merged.accountCalled('Bank')!.amount, 900000, reason: 'both payments left the one account');
    await change(before);
    await expectSameAfterLoading();

    // The name is free again, and a new account under it has nothing to do with the merged one.
    await load();
    await change(money.withMerged(money.accountCalled('Bank again')!, into: money.accountCalled('Bank')!));
    await change(money.withAccount(const Account(name: 'Bank again', kind: AccountKind.bank, amount: null)));
    await load();
    expect(money.entries.map((e) => e.account), ['Bank', 'Bank']);
    expect(money.accounts, hasLength(4));
  });

  test('interest, and giving it away, come back', () async {
    await change(money.copyWith(settings: money.settings.copyWith(interestIs: InterestIs.givenAway)));
    const id = '00000000-0000-4000-8000-0000000000aa';
    await supabase.sql(
      "insert into public.entries (id, user_id, kind, to_account, amount_minor, happened_at, party, label) "
      "select '$id', user_id, 'money_in', id, 14000, '2026-12-20T06:00:00Z', 'Interest', 'interest' "
      "from public.accounts where name = 'Bank'",
    );
    await load();
    expect(money.leftToGive, 14000);
    await change(money.withInterestGiven(from: 'Bank'));
    await expectSameAfterLoading();
    expect(money.leftToGive, 0);
    await change(money.withIslamic('Bank', true));
    await expectSameAfterLoading();
    expect(money.accountCalled('Bank')!.isIslamic, isTrue);
  });

  test('labels on an entry come back, and so does taking them off', () async {
    await change(money.withEntry(entry('Shop')));
    await change(money.withLabels(money.entries.single, ['Trip', 'Work']));
    expect((await expectSameAfterLoading()).entries.single.labels, ['Trip', 'Work']);
    await change(money.withLabels(money.entries.single, []));
    expect((await expectSameAfterLoading()).entries.single.labels, isEmpty);
  });

  test('a split entry comes back with each part and its link, and making it one again too (T13)', () async {
    await change(money.withEntry(entry('Passport office', amount: 575000)));
    await change(money.withEntry(entry('Zibbo Quarn', amount: 1200000)));
    Entry named(String name) => money.entries.firstWhere((e) => e.name == name);
    final passport = named('Passport office');
    await change(
      money.withChanged(
        named('Zibbo Quarn'),
        named('Zibbo Quarn').copyWith(
          category: 'Family',
          parts: [Part('Travel', 300000, goesWith: passport.id)],
        ),
      ),
    );
    final loaded = await expectSameAfterLoading();
    expect(loaded.entries.firstWhere((e) => e.name == 'Zibbo Quarn').shares, [('Family', 900000), ('Travel', 300000)]);
    await change(money.withChanged(named('Zibbo Quarn'), named('Zibbo Quarn').copyWith(parts: const [])));
    expect((await expectSameAfterLoading()).entries.firstWhere((e) => e.name == 'Zibbo Quarn').isSplit, isFalse);
  });

  test('sorting a whole shop comes back for each of its entries, and Undo too', () async {
    await supabase.sql(
      "insert into public.entries (user_id, kind, from_account, amount_minor, happened_at, party) "
      "select user_id, 'spend', id, n * 1000, '2026-12-10T06:00:00Z', 'Corner shop' "
      "from public.accounts, generate_series(1, 3) n where name = 'Bank'",
    );
    await load();
    final question = money.questions.single;
    final answer = question.answers.firstWhere((a) => a.change?.isForShop ?? false).withCategory('Food');
    await change(money.withAnswer(question.id, answer));
    final sorted = await expectSameAfterLoading();
    expect(sorted.entries.map((e) => e.category), ['Food', 'Food', 'Food']);
    expect(sorted.questions, isEmpty);
    await change(money.withoutAnswer(question.id));
    expect((await expectSameAfterLoading()).entries.map((e) => e.category).toSet(), {'Not sorted'});
  });

  group('an answer', () {
    /// Two entries from messages, and a question about them.
    Future<void> ask(String type, {required bool arrives}) async {
      await supabase.sql("""
        insert into public.entries (id, user_id, key, kind, from_account, to_account, amount_minor, happened_at, party)
          select ('00000000-0000-4000-8000-00000000000' || n)::uuid, a.user_id, ('00000000-0000-4000-8000-0000000000f' || n)::uuid,
            case when n = 2 and $arrives then 'transfer_in' else 'spend' end,
            case when n = 2 and $arrives then null else a.id end, case when n = 2 and $arrives then a.id end,
            20000 * (3 - n), '2026-12-10T06:00:00Z', 'Shop ' || n
          from public.accounts a, generate_series(1, 2) n where a.name = 'Bank';
      """);
      final detail = type == 'possible_payback'
          ? '{"entry": "00000000-0000-4000-8000-0000000000f2", "purchases": ["00000000-0000-4000-8000-0000000000f1"]}'
          : '{"entries": ["00000000-0000-4000-8000-0000000000f1", "00000000-0000-4000-8000-0000000000f2"]}';
      await supabase.sql(
        "insert into public.questions (user_id, type, key, detail) "
        "select user_id, '$type', 'k', '$detail' from public.accounts where name = 'Bank'",
      );
      // Sorted already, so that only this one question is asked.
      await supabase.sql(
        "insert into public.shops (user_id, name) select user_id, 'SHOP ' || n "
        "from public.accounts, generate_series(1, 2) n where name = 'Bank'",
      );
      await load();
    }

    test('comes back for a duplicate, both ways, and when it is taken back', () async {
      await ask('possible_duplicate', arrives: false);
      final question = money.questions.single;
      final start = money;
      for (final answer in question.answers) {
        await change(money.withAnswer(question.id, answer));
        expect((await expectSameAfterLoading()).questions, isEmpty, reason: answer.name);
        await change(money.withoutAnswer(question.id));
        final loaded = await expectSameAfterLoading();
        expect(loaded.questions, hasLength(1));
        expect(loaded.entries, hasLength(start.entries.length));
      }
    });

    test('takes a friend’s share off, and the account keeps the money', () async {
      await ask('possible_payback', arrives: true);
      final question = money.questions.single;
      await change(money.withAnswer(question.id, question.answers.first));
      final before = amounts();
      await load();
      expect((money.entries.single.wholeAmount, money.entries.single.paidBack), (40000, 20000));
      expect(amounts(), before);
    });
  });

  test('"Moved to Cash" raises Cash after loading again, and Undo lowers it', () async {
    await change(money.withAmount('Cash', 100000));
    await supabase.sql("""
      insert into public.questions (user_id, type, key, detail)
        select user_id, 'missing_money', 'k', jsonb_build_object('account', id, 'currency', 'BDT', 'minor', -50000,
          'after', 1796688000000, 'before', 1796860800000)
        from public.accounts where name = 'Bank';
    """);
    int cash() => money.accountCalled('Cash')!.amount!;
    Future<String> answer() async {
      await load();
      final question = money.questions.single;
      await change(money.withAnswer(question.id, question.answers.firstWhere((a) => a.name == 'Cash')));
      return question.id;
    }

    // Undo right after the answer, as the app offers it.
    final id = await answer();
    await change(money.withoutAnswer(id));
    await load();
    expect((cash(), money.questions.length), (100000, 1));
    await answer();
    await load();
    expect((cash(), money.accountCalled('Bank')!.amount), (150000, 1000000));
  });

  test('a bank payment that was the card’s bill comes back as a move, and Undo makes it spending', () async {
    await supabase.sql("""
      insert into public.entries (user_id, key, kind, from_account, amount_minor, happened_at, party)
        select user_id, '00000000-0000-4000-8000-0000000000f1', 'spend', id, 50000, '2026-12-09T06:00:00Z', 'Paid'
        from public.accounts where name = 'Bank';
    """);
    await supabase.sql("""
      insert into public.questions (user_id, type, key, detail)
        select user_id, 'missing_money', 'k', jsonb_build_object('account', id, 'currency', 'BDT', 'minor', 50000,
          'after', 1796688000000, 'before', 1796860800000, 'related', '["00000000-0000-4000-8000-0000000000f1"]'::jsonb)
        from public.accounts where name = 'Card';
    """);
    await supabase.sql("insert into public.shops (user_id, name) select user_id, 'PAID' from public.accounts limit 1");
    await load();
    final question = money.questions.single;
    await change(money.withAnswer(question.id, question.answers.first));
    final paid = (await expectSameAfterLoading()).entries.single;
    expect((paid.kind, paid.account, paid.toAccount), (EntryKind.moved, 'Bank', 'Card'));
    await change(money.withoutAnswer(question.id));
    final back = await expectSameAfterLoading();
    expect((back.entries.single.kind, back.questions.length), (EntryKind.spent, 1));
  });

  test('an entry changed twice keeps both changes', () async {
    await change(money.withEntry(entry('Shop')));
    final one = money.entries.single;
    await change(money.withChanged(one, one.copyWith(note: 'Lunch')));
    await change(money.withChanged(money.entries.single, money.entries.single.copyWith(name: 'Café')));
    await expectSameAfterLoading();
    expect((money.entries.single.note, money.entries.single.name), ('Lunch', 'Café'));
  });
}
