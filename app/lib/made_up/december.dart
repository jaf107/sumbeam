import '../money/my_money.dart';
import '../look/icons.dart';
import '../money/account.dart';
import '../money/card_fee.dart';
import '../money/card_limit.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/expected.dart';
import '../money/investment.dart';
import '../money/monthly_bill.dart';
import '../money/source.dart';
import '../money/statement.dart';
import '../money/taka.dart';
import '../settings/settings.dart';
import 'questions.dart';

/// An invented person's December, the same one the prototype shows. Nothing here is real.
final december = MyMoney(
  today: _dec(25),
  settings: const Settings(signIns: {SignIn.email: 'you@example.com'}),
  sources: const [
    Source(
      kind: SourceKind.gmail,
      latest: 'today at 2:14 pm',
      found: [('BRAC Bank', 96), ('Trust Bank', 41), ('EBL', 32)],
    ),
    Source(kind: SourceKind.sms, latest: 'today', found: [('bKash', 38), ('BRAC Bank', 7)]),
  ],
  questions: commonQuestions(shop: _idOf('M S Enterprise'), dinner: _idOf('Sultan’s Dine')),
  investments: [
    Investment(
      name: 'IDLC mutual fund',
      kind: InvestmentKind.monthly,
      putIn: taka(180000),
      worth: taka(192400),
      checkedOn: _dec(1),
      monthly: taka(5000),
      monthlyDay: 1,
      fromAccount: 'BRAC Bank',
      payments: [(_dec(1), taka(5000)), (_nov(1), taka(5000)), (day(2026, 10, 1), taka(5000))],
    ),
    Investment(
      name: 'iHarvst',
      kind: InvestmentKind.hasEnd,
      putIn: taka(40000),
      startedOn: day(2026, 8, 15),
      endsOn: day(2027, 2, 15),
      expected: taka(46000),
      payments: [(day(2026, 8, 15), taka(40000))],
    ),
  ],
  accounts: [
    Account(name: 'BRAC Bank', kind: AccountKind.bank, amount: taka(86400), updatedBy: UpdatedBy.email),
    Account(name: 'Trust Bank', kind: AccountKind.bank, amount: taka(31750), updatedBy: UpdatedBy.email),
    Account(name: 'Cash', kind: AccountKind.cash, amount: taka(4200), countedOn: _dec(20)),
    Account(name: 'bKash', kind: AccountKind.mobileWallet, amount: taka(3150), updatedBy: UpdatedBy.sms),
    Account(
      name: 'BRAC card',
      kind: AccountKind.card,
      amount: taka(18640),
      updatedBy: UpdatedBy.email,
      bill: CardBill(amount: taka(15400), minimum: taka(770), dueOn: day(2027, 1, 5), arrivedOn: _dec(24)),
      fee: CardFee(
        target: FeeTarget(FeeCount.spending, taka(150000), correction: taka(40000)),
        startsOn: day(2026, 3, 31),
        fee: taka(5000),
        mustAsk: true,
      ),
      limit: CardLimit(kind: LimitKind.one, isChosen: true, taka: taka(200000), takaLeft: taka(181360)),
    ),
    Account(
      name: 'EBL card',
      kind: AccountKind.card,
      amount: taka(9360),
      updatedBy: UpdatedBy.email,
      bill: CardBill(amount: taka(8200), minimum: taka(500), dueOn: day(2027, 1, 12), arrivedOn: _dec(24)),
      fee: CardFee(
        target: const FeeTarget(FeeCount.purchases, 24, correction: 6),
        startsOn: day(2026, 6, 30),
        fee: taka(3000),
      ),
      // ৳6,900 used of the taka part and $20 of the dollar part, which is ৳2,460 at the last rate.
      limit: CardLimit(
        kind: LimitKind.parts,
        isChosen: true,
        taka: taka(150000),
        dollar: 100000,
        takaLeft: taka(143100),
        dollarLeft: 98000,
      ),
    ),
  ],
  bills: [
    MonthlyBill(name: 'House rent', amount: taka(18000), date: 1, icon: AppIcon.home, doneUntil: _dec(1)),
    MonthlyBill(name: 'Internet', amount: taka(1500), date: 3, doneUntil: _dec(3)),
  ],
  expected: [
    Expected(
      name: Expected.salary,
      amount: taka(95000),
      when: When(day(2027, 1, 5)),
      everyMonth: true,
      date: 5,
      into: 'BRAC Bank',
    ),
  ],
  entries: [
    for (final (i, (date, name, category, amount)) in _spent.indexed)
      Entry(
        id: 'spent$i',
        kind: EntryKind.spent,
        day: date,
        name: name,
        category: category,
        amount: taka(amount),
        account: _accountFor(name, category),
        source: _sourceFor(_accountFor(name, category)),
      ),
    _income('lastSalary', _nov(5), 'Salary', 95000, 'BRAC Bank'),
    Entry(
      id: 'interest',
      kind: EntryKind.income,
      day: _dec(1),
      name: 'Bank interest',
      category: 'Income',
      amount: taka(210),
      account: 'Trust Bank',
      source: EntrySource.email,
      interest: Interest.added,
    ),
    _other('salary', EntryKind.income, 5, 'Salary', 95000, 'BRAC Bank'),
    _other('invested', EntryKind.moved, 1, 'IDLC mutual fund', 5000, 'BRAC Bank', 'IDLC mutual fund'),
    _other('topup', EntryKind.moved, 10, 'bKash top-up', 3000, 'BRAC Bank', 'bKash'),
    _other('withdrawal', EntryKind.moved, 16, 'Cash withdrawal', 5000, 'BRAC Bank', 'Cash'),
    _other('cardbill', EntryKind.moved, 23, 'BRAC card bill', 12000, 'BRAC Bank', 'BRAC card'),
  ],
  statements: [
    CardStatement(id: 's-dec', card: 'BRAC card', billedOn: _dec(24), lines: 23, toCheck: 0),
    CardStatement(id: 's-nov', card: 'BRAC card', billedOn: _nov(24), lines: 18, toCheck: 0),
  ],
);

String _idOf(String name) => 'spent${_spent.indexWhere((e) => e.$2 == name)}';

DateTime _nov(int date) => day(2026, 11, date);
DateTime _dec(int date) => day(2026, 12, date);

Entry _income(String id, DateTime day, String name, int amount, String account) => Entry(
  id: id,
  kind: EntryKind.income,
  day: day,
  name: name,
  category: 'Income',
  amount: taka(amount),
  account: account,
  source: _sourceFor(account),
);

Entry _other(String id, EntryKind kind, int date, String name, int amount, String account, [String? toAccount]) =>
    Entry(
      id: id,
      kind: kind,
      day: _dec(date),
      name: name,
      category: kind == EntryKind.income ? 'Income' : 'Transfer',
      amount: taka(amount),
      account: account,
      toAccount: toAccount,
      source: _sourceFor(account),
    );

EntrySource _sourceFor(String account) => switch (account) {
  'Cash' => EntrySource.typed,
  'bKash' => EntrySource.sms,
  'Trust Bank' => EntrySource.email,
  _ => EntrySource.emailAndSms,
};

String _accountFor(String name, String category) => switch (name) {
  'Daraz' || 'Aarong' => 'EBL card',
  'Chaldal' || 'Foodpanda' => 'bKash',
  'Star Kabab' => 'Cash',
  _ when category == 'Transport' => 'bKash',
  _ when category == 'Bills' => 'BRAC Bank',
  _ => 'BRAC card',
};

final _spent = [
  (_nov(3), 'Shwapno', 'Food', 14900),
  (_nov(6), 'Aarong', 'Shopping', 11050),
  (_nov(9), 'Gas and service charge', 'Bills', 8000),
  (_nov(12), 'Walton', 'Household', 5450),
  (_nov(17), 'Pathao', 'Transport', 3900),
  (_nov(20), 'Birthday gift', 'Gifts', 1200),
  (_nov(24), 'Lazz Pharma', 'Health', 900),
  (_nov(26), 'Shwapno', 'Food', 1400),
  (_nov(27), 'Walton', 'Household', 8200),
  (_nov(28), 'Uber', 'Transport', 640),
  (_nov(29), 'Star Cineplex', 'Fun', 900),
  (_nov(29), 'Star Kabab', 'Food', 900),
  (_nov(30), 'Wedding gift', 'Gifts', 2400),
  (_dec(1), 'Meena Bazar', 'Food', 620),
  (_dec(1), 'Pathao', 'Transport', 330),
  (_dec(2), 'Chaldal', 'Food', 1000),
  (_dec(2), 'Pathao', 'Transport', 240),
  (_dec(3), 'Internet', 'Bills', 1500),
  (_dec(3), 'Star Kabab', 'Food', 1100),
  (_dec(4), 'Uber', 'Transport', 480),
  (_dec(5), 'Electricity', 'Bills', 2000),
  (_dec(5), 'Bata', 'Shopping', 1900),
  (_dec(6), 'North End', 'Food', 420),
  (_dec(6), 'Pathao', 'Transport', 300),
  (_dec(7), 'Chaldal', 'Food', 1100),
  (_dec(8), 'Lazz Pharma', 'Health', 640),
  (_dec(9), 'Shwapno', 'Food', 1280),
  (_dec(9), 'Pathao', 'Transport', 220),
  (_dec(10), 'Daraz', 'Shopping', 2250),
  (_dec(11), 'Pathao', 'Transport', 380),
  (_dec(12), 'Gas and service charge', 'Bills', 4000),
  (_dec(12), 'Aarong', 'Shopping', 3200),
  (_dec(13), 'Star Kabab', 'Food', 900),
  (_dec(14), 'Shwapno', 'Food', 1130),
  (_dec(14), 'Uber', 'Transport', 220),
  (_dec(15), 'Foodpanda', 'Food', 760),
  (_dec(16), 'Lazz Pharma', 'Health', 780),
  (_dec(16), 'Sultan’s Dine', 'Food', 1200),
  (_dec(17), 'Pathao', 'Transport', 560),
  (_dec(18), 'Daraz', 'Shopping', 1900),
  (_dec(18), 'Foodpanda', 'Food', 800),
  (_dec(19), 'Phone and data', 'Bills', 500),
  (_dec(19), 'Chaldal', 'Food', 990),
  (_dec(20), 'North End', 'Food', 460),
  (_dec(20), 'Uber', 'Transport', 380),
  (_dec(21), 'Foodpanda', 'Food', 1170),
  (_dec(22), 'Shwapno', 'Food', 1660),
  (_dec(23), 'Aarong', 'Shopping', 2890),
  (_dec(24), 'Chaldal', 'Food', 960),
  (_dec(24), 'M S Enterprise', 'Not sorted', 1250),
  (_dec(25), 'Shwapno', 'Food', 1860),
  (_dec(25), 'Pathao', 'Transport', 220),
];
