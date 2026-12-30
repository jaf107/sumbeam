import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/loading/limit_gap_question.dart';
import 'package:sumbeam/look/icons.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/money/card_limit.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/money/question.dart';

// The made-up BRAC card, with two alerts that agree, and its bank saying [gap] less is left than the app counts.
(MyMoney, Question) _asked(int gap) {
  final card = december.accountCalled('BRAC card')!;
  final limit = card.limit;
  final steady = CardLimit(
    kind: LimitKind.one,
    isChosen: true,
    taka: limit.taka,
    takaLeft: limit.taka! - card.amount! - gap,
    steadySince: DateTime.utc(2026, 12, 20),
  );
  final money = december.withLimit(card.name, steady);
  final question = limitGapQuestion(
    money.accountCalled(card.name)!,
    entries: money.entries,
    accounts: money.accounts,
    iconOf: (_) => AppIcon.shopping,
  )!;
  return (money.copyWith(questions: [question]), question);
}

Answer _called(Question question, String name) => question.answers.firstWhere((a) => a.name == name);

void main() {
  test('less left than the app counts asks about a charge, and "Add the charge" adds to what is owed', () {
    final (money, question) = _asked(500000);
    expect(question.title, 'Is a charge missing?');
    expect(question.answers.map((a) => a.name), [
      'Add the charge',
      'Correct what I owe',
      'Correct the limit',
      'Stop asking',
    ]);
    final owed = money.accountCalled('BRAC card')!.amount!;
    final answered = money.withAnswer(question.id, _called(question, 'Add the charge').withCategory('Fees'));
    expect(answered.accountCalled('BRAC card')!.amount, owed + 500000);
    expect(answered.withoutAnswer(question.id).accountCalled('BRAC card')!.amount, owed);
  });

  test('more left asks about a payment, and a new payment moves money from an own account to the card', () {
    final (money, question) = _asked(-500000);
    expect(question.title, 'Is a payment missing?');
    final payment = _called(question, 'Add a payment');
    final fromBank = payment.options.firstWhere((o) => o.name == 'New payment');
    final from = fromBank.adds.single.account;
    final (owed, had) = (money.accountCalled('BRAC card')!.amount!, money.accountCalled(from)!.amount!);
    final answered = money.withAnswer(question.id, fromBank);
    expect(answered.accountCalled('BRAC card')!.amount, owed - 500000);
    expect(answered.accountCalled(from)!.amount, had - 500000);
  });

  test('"Stop asking" is kept for this gap only, and Undo forgets it', () {
    final (money, question) = _asked(500000);
    final stopped = money.withAnswer(question.id, _called(question, 'Stop asking'));
    expect(stopped.settings.notQuiet, contains(question.id));
    expect(limitGapId(money.accountCalled('BRAC card')!, 600000), isNot(question.id));
    expect(stopped.withoutAnswer(question.id).settings.notQuiet, isNot(contains(question.id)));
  });

  test('nothing is asked when it adds up', () {
    final card = december.accountCalled('BRAC card')!;
    final question = limitGapQuestion(
      card,
      entries: december.entries,
      accounts: december.accounts,
      iconOf: (_) => AppIcon.shopping,
    );
    expect(question, isNull);
  });
}
