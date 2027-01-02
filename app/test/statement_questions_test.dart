import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/loading/statement_questions.dart';
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/question.dart';

/// The Inbox questions about a card statement (CC18). Everything here is invented.
void main() {
  const card = Account(name: 'Card A', kind: AccountKind.card, amount: 0);
  const bank = Account(name: 'Bank A', kind: AccountKind.bank, amount: 0);
  final paid = Entry(
    id: 'e1',
    kind: EntryKind.moved,
    day: day(2026, 12, 5),
    name: 'Transfer',
    category: 'Transfer',
    amount: 1000000,
    account: 'Bank A',
  );
  final questions = StatementQuestions([card, bank], {'c1': 'Card A'}, {'k1': paid});
  Map<String, Object?> line(String kind, int minor) => {
    'card': 'c1',
    'line': {
      'on': '2026-12-05',
      'words': 'SAMPLE WORDS',
      'amount': {'minor': minor, 'currency': 'BDT'},
      'kind': kind,
    },
  };

  test('a missing purchase adds spending, and a fee keeps the bank’s name', () {
    final q = questions.build('q1', 'statement_line', line('purchase', 124000))!;
    expect(q.title, 'Add this payment?');
    expect([for (final a in q.answers) a.name], ['Add it', 'Already added']);
    expect(q.answers.first.adds.single.kind, EntryKind.spent);
    final fee = questions.build('q2', 'statement_line', line('fee', 57500))!;
    expect((fee.title, fee.answers.first.adds.single.name), ('Add this fee?', 'Sample Words'));
    expect((fee.short, fee.facts.last.$2), ('Sample Words', 'Sample Words · only on the statement'));
  });

  test('a missing card payment pairs with the bank’s move out of the same amount, and is never spending', () {
    final q = questions.build('q3', 'statement_line', line('cardPayment', 1000000))!;
    final add = q.answers.first;
    expect((add.effect, add.change?.entryId, add.change?.movedTo), (Effect.none, 'e1', 'Card A'));
  });

  test('without a matching move, it asks which account paid', () {
    final q = questions.build('q4', 'statement_line', line('cardPayment', 50000))!;
    expect(q.answers.first.options.map((o) => o.name), ['Bank A']);
    expect(q.answers.first.options.single.adds.single.toAccount, 'Card A');
  });

  test('an entry missing from the statement is held until the person keeps, moves or removes it', () {
    final q = questions.build('q5', 'statement_entry', {'card': 'c1', 'entry': 'k1'})!;
    expect(q.holds, [paid]);
    expect(q.answers.map((a) => a.name), ['Keep it', 'Other card', 'Remove']);
  });
  test('“Already added” lets the person pick the card’s entry near that day', () {
    final shop = Entry(
      id: 'e2',
      kind: EntryKind.spent,
      day: day(2026, 12, 7),
      name: 'Sample shop',
      category: 'Food',
      amount: 120000,
      account: 'Card A',
    );
    final q = StatementQuestions([card, bank], {'c1': 'Card A'}, {
      'k1': paid,
      'k2': shop,
    }).build('q6', 'statement_line', line('purchase', 124000))!;
    final already = q.answers.last;
    expect(already.needs, Needs.option);
    expect([for (final o in already.options) o.name], ['Sample shop']);
    final none = questions.build('q7', 'statement_line', line('purchase', 124000))!.answers.last;
    expect((none.needs, none.options.length), (Needs.nothing, 0));
  });

  test('a refund line asks which of the card’s purchases came back', () {
    final shop = Entry(
      id: 'e3',
      kind: EntryKind.spent,
      day: day(2026, 12, 2),
      name: 'Sample shop',
      category: 'Food',
      amount: 50000,
      account: 'Card A',
    );
    final add = StatementQuestions([card, bank], {'c1': 'Card A'}, {
      'k3': shop,
    }).build('q8', 'statement_line', line('refund', 20000))!.answers.first;
    expect([for (final o in add.options) o.name], ['Sample shop', 'Not here']);
    expect((add.options.first.change?.entryId, add.options.first.change?.paidBack), ('e3', 20000));
    expect(add.options.last.adds.single.kind, EntryKind.income);
  });
}
