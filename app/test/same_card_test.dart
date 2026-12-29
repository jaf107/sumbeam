import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/loading/read_money.dart';
import 'package:sumbeam/loading/rows.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/saving/changes_between.dart';
import 'package:sumbeam/saving/saved.dart';

/// A new card number from a sender that writes about a card the person has. Everything here is invented.
Tables _tables({List<String> sameSender = const ['visa']}) => Tables({
  'accounts': [
    {
      'id': 'visa',
      'name': 'Sample Visa',
      'type': 'card',
      'status': 'open',
      'tails': ['1234'],
    },
    {
      'id': 'bank',
      'name': 'Sample Bank',
      'type': 'bank',
      'status': 'open',
      'tails': ['5555'],
    },
  ],
  'questions': [
    {
      'id': 'q',
      'key': 'new_account:9876',
      'type': 'new_account',
      'detail': {
        'tail': '9876',
        'sender': 'alerts@samplebank.example',
        'messages': 4,
        'name': 'Sample Bank card',
        'isCard': true,
        'sameSender': sameSender,
      },
    },
  ],
});

void main() {
  test('"Same card as" shows only for a card its sender already writes about', () {
    final answers = readMoney(_tables(), today: day(2026, 12, 29)).questions.single.answers;
    expect(answers.map((a) => a.name), ['Yes, add it', 'Same card as Sample Visa, ••1234', 'Not mine']);
    final alone = readMoney(_tables(sameSender: []), today: day(2026, 12, 29)).questions.single.answers;
    expect(alone.map((a) => a.name), ['Yes, add it', 'Not mine']);
    final notCard = readMoney(_tables(sameSender: ['bank']), today: day(2026, 12, 29)).questions.single.answers;
    expect(notCard, hasLength(2));
  });

  test('the answer merges the new card into the old one, and Undo puts both back, on screen and in what is saved', () {
    final tables = _tables();
    final money = readMoney(tables, today: day(2026, 12, 29));
    final question = money.questions.single;
    final joined = money.withAnswer(question.id, question.answers[1]);
    expect(joined.accounts.map((a) => a.name), ['Sample Visa', 'Sample Bank']);
    final visa = joined.accountCalled('Sample Visa')!;
    expect(visa.merged.map((p) => p.endings), [
      ['9876'],
    ]);

    final kept = Saved.from(tables, money);
    final saved = changesBetween(money, joined, kept, now: DateTime.utc(2026, 12, 29));
    final row = saved.singleWhere((c) => c.table == 'accounts').row;
    expect((row['status'], row['merged_into'], row['type']), ('merged', 'visa', 'card'));
    expect(row['tails'], ['9876']);
    expect(row['id'], visa.merged.single.key, reason: 'after a reload, Undo finds the row by the card’s key');

    final undone = joined.withoutAnswer(question.id);
    expect(undone.accounts.map((a) => a.name), ['Sample Visa', 'Sample Bank']);
    expect(undone.accountCalled('Sample Visa')!.merged, isEmpty);
    final back = changesBetween(joined, undone, kept, now: DateTime.utc(2026, 12, 29));
    final gone = back.singleWhere((c) => c.table == 'accounts').row;
    expect((gone['id'], gone['status']), (row['id'], 'removed'));
  });
}
