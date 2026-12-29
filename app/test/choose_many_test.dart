import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/inbox/inbox_screen.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/money_store.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/money/question.dart';
import 'package:sumbeam/money/taka.dart';
import 'package:sumbeam/shared/notice_bar.dart';
import 'package:sumbeam/shared/tap_area.dart';

import 'support.dart';

Entry _entry(String id, String name, {EntryKind kind = EntryKind.spent, String? to}) => Entry(
  id: id,
  kind: kind,
  day: day(2026, 12, 20),
  name: name,
  category: kind == EntryKind.moved ? 'Transfer' : 'Not sorted',
  amount: taka(250),
  account: 'bKash',
  toAccount: to,
);

/// An invented payment at [shop] that Sumbeam is not sure about.
Question _payment(String id, {String shop = 'Sample Cafe'}) => Question(
  id: id,
  title: 'Where did it go?',
  amount: '−৳250',
  account: 'bKash',
  waiting: taka(250),
  holds: [_entry('$id held', shop)],
  answers: [
    Answer('Spent', group: 'Spent', adds: [_entry('$id spent', shop)], needs: Needs.category),
    Answer(
      'Cash',
      group: 'Moved',
      done: 'Moved to Cash',
      adds: [_entry('$id moved', shop, kind: EntryKind.moved, to: 'Cash')],
    ),
  ],
);

final _odd = Question(
  id: 'odd',
  title: 'Is this interest?',
  account: 'bKash',
  answers: [
    Answer('Interest', adds: [_entry('odd added', 'Interest', kind: EntryKind.income)]),
  ],
);

final _three = [_payment('one'), _payment('two'), _payment('three')];

MyMoney _with(List<Question> questions) => december.copyWith(questions: questions);

MoneyStore _store(WidgetTester tester) => MoneyScope.read(tester.element(find.byType(InboxScreen)));

/// The Undo in the notice, not the one on a card.
Future<void> _undo(WidgetTester tester) async {
  await tester.tap(find.descendant(of: find.byType(NoticeBar), matching: find.byType(TapArea)).last);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);

  group('shared answers', () {
    test('are those every chosen question has', () {
      expect(sharedAnswers(_three).map((a) => a.name), ['Spent', 'Cash']);
    });

    test('are none when one question has other answers', () {
      expect(sharedAnswers([..._three, _odd]), isEmpty);
    });

    test('leave out answers that need their own amount', () {
      final own = Question(
        id: 'own',
        title: 'How much?',
        answers: const [Answer('Cash', group: 'Moved', needs: Needs.amount)],
      );
      expect(sharedAnswers([_three.first, own]), isEmpty);
    });
  });

  testWidgets('one answer for all chosen is the same as answering each by hand, and Undo brings all back', (
    tester,
  ) async {
    final start = _with(_three);
    await openApp(tester, data: start);
    await tap(tester, RegExp('^Inbox'));
    await tap(tester, 'Choose');
    await tap(tester, 'Choose all 3');
    expect(words('3 chosen'), findsOneWidget);
    await tap(tester, 'Cash');

    var byHand = start;
    for (final question in _three) {
      byHand = byHand.withAnswer(question.id, question.answers.last);
    }
    final store = _store(tester);
    expect(store.now.entries, byHand.entries);
    expect(store.now.openQuestions, isEmpty);
    expect(find.text('Moved to Cash'), findsNWidgets(3));

    await _undo(tester);
    expect(store.now.entries, start.entries);
    expect(store.now.openQuestions, hasLength(3));
  });

  testWidgets('chosen questions with no shared answer open one by one', (tester) async {
    await openApp(tester, data: _with([_three[0], _three[1], _odd]));
    await tap(tester, RegExp('^Inbox'));
    await tap(tester, 'Choose');
    await tap(tester, 'Choose all 3');
    expect(button('No answer fits all. Open them one by one.'), findsOneWidget);
    expect(button('Cash'), findsNothing);
  });

  testWidgets('one answer offers the same for the others from that shop', (tester) async {
    final start = _with([..._three, _payment('elsewhere', shop: 'Sample Taxi')]);
    await openApp(tester, data: start);
    await tap(tester, RegExp('^Inbox'));
    await tester.tap(button('Cash').first);
    await tester.pumpAndSettle();
    expect(find.text('Same for 2 more from Sample Cafe?'), findsOneWidget);
    await tester.tap(button('Yes'));
    await tester.pumpAndSettle();
    final store = _store(tester);
    expect(store.now.openQuestions.map((q) => q.id), ['elsewhere']);
    await _undo(tester);
    expect(store.now.openQuestions, hasLength(3));
  });
}
