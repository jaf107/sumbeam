import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/inbox/about.dart';
import 'package:sumbeam/look/looks.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/made_up/questions.dart';
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/money/question.dart';
import 'package:sumbeam/money/taka.dart';

import 'support.dart';

MyMoney _with({List<Question>? questions, List<Account>? accounts, DateTime? today}) => MyMoney(
  today: today ?? december.today,
  accounts: accounts ?? december.accounts,
  entries: december.entries,
  bills: december.bills,
  expected: december.expected,
  investments: december.investments,
  questions: questions ?? const [],
);

Question _question(String id) => december.questions.firstWhere((q) => q.id == id);

int _spent(MyMoney money) => money.entries.where((e) => e.kind == EntryKind.spent).fold(0, (sum, e) => sum + e.amount);

Future<void> _openInbox(WidgetTester tester) => tap(tester, RegExp('^Inbox'));

void main() {
  setUpAll(loadFonts);
  WidgetController.hitTestWarningShouldBeFatal = true;

  group('an answer', () {
    test('taken back leaves everything as it was', () {
      for (final question in [...december.openQuestions, ...rareQuestions]) {
        for (final answer in question.answers) {
          final start = _with(questions: [question]);
          final after = start.withAnswer(question.id, answer).withoutAnswer(question.id);
          expect(after.entries, start.entries, reason: '${question.id}, ${answer.name}');
          expect(after.learned, start.learned);
          expect(after.openQuestions, hasLength(1));
        }
      }
    });

    test('never changes what is in an account', () {
      final question = _question('moved');
      final after = december.withAnswer('moved', question.answers.first);
      expect(after.have, december.have);
      expect(_spent(after), _spent(december));
    });

    test('takes a friend’s share off the purchase', () {
      final after = december.withAnswer('friend', _question('friend').answers.first);
      expect(_spent(after), _spent(december) - taka(600));
    });

    test('about a deleted entry is left out', () {
      final dinner = december.entries.firstWhere((e) => e.name == 'Sultan’s Dine');
      final shop = december.entries.firstWhere((e) => e.name == 'M S Enterprise');
      final open = december.withoutEntry(dinner).withoutEntry(shop).openQuestions;
      expect(open.map((q) => q.id), isNot(contains('shop')));
      expect(open.firstWhere((q) => q.id == 'friend').answers.single.name, 'No, new money');
    });
  });

  test('says how much waits', () {
    expect(december.waitingText, '৳21,700');
    expect(_with(questions: rareQuestions).waitingText, '৳4,999 or more');
    expect(empty.waitingText, '');
  });

  testWidgets('answers stay in sight with Undo, and are gone on the next visit', (tester) async {
    await openApp(tester);
    await _openInbox(tester);
    expect(button('5 to answer'), findsOneWidget);
    await tester.tap(button('Shopping').first);
    await tester.pumpAndSettle();
    expect(find.text('Shopping, −৳640'), findsOneWidget);
    expect(button('4 to answer'), findsOneWidget);
    await tap(tester, 'Undo');
    expect(button('5 to answer'), findsOneWidget);
    await tap(tester, 'Two payments');
    await backToTabs(tester);
    await tap(tester, 'Accounts');
    await _openInbox(tester);
    expect(words('Paid twice?'), findsNothing);
  });

  testWidgets('“No, I paid” asks for a category', (tester) async {
    await openApp(tester);
    await _openInbox(tester);
    await tap(tester, 'No, I paid');
    await tester.tap(button('Family'));
    await tester.pumpAndSettle();
    expect(find.text('Family, −৳20,000'), findsOneWidget);
  });

  testWidgets('a label can go on what was just answered', (tester) async {
    await openApp(tester);
    await _openInbox(tester);
    await tester.tap(button('Shopping').first);
    await tester.pumpAndSettle();
    await tap(tester, 'Add a label');
    await tester.enterText(find.byType(EditableText), 'Sylhet trip');
    await tester.pumpAndSettle();
    await tap(tester, 'Icon: pin');
    await tap(tester, 'Add');
    await tap(tester, 'Add a label');
    expect(tester.getSemantics(button('Sylhet trip')), isSemantics(isSelected: true, label: 'Sylhet trip'));
    await tester.tap(button('Sylhet trip'));
    await tester.pumpAndSettle();
    await tap(tester, 'Add a label');
    expect(tester.getSemantics(button('Sylhet trip')), isSemantics(isSelected: false, label: 'Sylhet trip'));
  });

  testWidgets('an account says what waits, until it is answered', (tester) async {
    await openApp(tester);
    await tap(tester, 'Accounts');
    await tap(tester, RegExp('^bKash,'));
    await tap(tester, RegExp('^৳640 not explained yet'));
    await tester.tap(button('Food').first);
    await tester.pumpAndSettle();
    await backToTabs(tester);
    expect(find.text('৳640 not explained yet'), findsNothing);
  });

  testWidgets('an unclear amount is typed', (tester) async {
    await openApp(tester, data: _with(questions: rareQuestions));
    await _openInbox(tester);
    await tap(tester, 'Type it');
    await tester.tap(button('7'));
    await tester.tap(button('00'));
    await tester.pumpAndSettle();
    await tester.tap(button('Save'));
    await tester.pumpAndSettle();
    expect(find.text('৳700 added'), findsOneWidget);
  });

  testWidgets('asks for what no message tells', (tester) async {
    await openApp(tester, data: _with(today: DateTime.utc(2027, 1, 2)));
    await _openInbox(tester);
    expect(button('2 to answer'), findsOneWidget);
    await tap(tester, 'Yes');
    await tap(tester, 'Still the same');
    expect(words('Nothing to confirm'), findsOneWidget);
  });

  group('filters', () {
    testWidgets('narrow the list down, one at a time', (tester) async {
      await openApp(tester);
      await _openInbox(tester);
      await tap(tester, 'Money out, 3');
      expect(words('Moved to yourself?'), findsNothing);
      expect(words('Paid twice?'), findsOneWidget);
      await tap(tester, RegExp('^Paid twice'));
      expect(button('0 of 3 answered'), findsOneWidget, reason: 'the page goes through the same ones');
      await tap(tester, 'Back');
      await tap(tester, 'Transfers, 1');
      expect(words('Moved to yourself?'), findsOneWidget);
      expect(words('Paid twice?'), findsNothing);
      await tap(tester, 'Yes');
      expect(find.text('Moved, not spent'), findsOneWidget, reason: 'it can still be undone');
      await tap(tester, 'All, 4');
      expect(words('Paid twice?'), findsOneWidget);
    });

    testWidgets('one account, and back to all', (tester) async {
      await openApp(tester);
      await _openInbox(tester);
      await tap(tester, 'Account');
      await tester.tap(button('bKash').last);
      await tester.pumpAndSettle();
      expect(words('Where did it go?'), findsOneWidget);
      expect(words('M S Enterprise'), findsNothing);
      await tap(tester, 'bKash, 2');
      await tap(tester, 'All accounts');
      expect(words('Paid twice?'), findsOneWidget);
    });

    testWidgets('each person chooses which ones are there', (tester) async {
      await openApp(tester);
      await _openInbox(tester);
      expect(button(RegExp('^Over')), findsNothing);
      await tap(tester, 'Transfers, 1');
      await tap(tester, 'Choose your filters');
      await tap(tester, 'Over ৳5,000');
      await tester.tap(button('Transfers'));
      await tester.pumpAndSettle();
      await tap(tester, 'Done');
      expect(button(RegExp('^Transfers')), findsNothing);
      expect(button('All, 5'), findsOneWidget, reason: 'the filter that was on is gone');
      await tap(tester, 'Over ৳5,000, 1');
      expect(words('Moved to yourself?'), findsOneWidget);
    });

    test('know what a shop and a friend’s money are about', () {
      final shop = About.question(december, _question('shop'));
      expect((shop.accounts.single, shop.kind), ('BRAC card', EntryKind.spent));
      final friend = About.question(december, _question('friend'));
      expect(friend.kind, EntryKind.income);
      expect(friend.accounts, {'bKash'});
    });
  });

  testWidgets('says so when nothing waits', (tester) async {
    await openApp(tester, data: _with());
    expect(button(RegExp('^Inbox')), findsNothing);
  });

  group('a question on its own page', () {
    Future<void> open(WidgetTester tester, String first, {List<Question>? questions}) async {
      await openApp(tester, data: questions == null ? null : _with(questions: questions));
      await _openInbox(tester);
      await tap(tester, RegExp('^$first'));
    }

    Future<void> swipe(WidgetTester tester, double distance) async {
      await tester.dragFrom(const Offset(195, 330), Offset(distance, 0));
      await tester.pumpAndSettle();
    }

    String dinner() => december.entries.firstWhere((e) => e.name == 'Sultan’s Dine').id;

    testWidgets('goes on to the next one, with Undo for the last', (tester) async {
      await open(tester, 'Where did it go');
      await tap(tester, 'Cash, Moved');
      expect(words('Moved to Cash'), findsOneWidget);
      expect(find.text('Did you pay North End twice?'), findsOneWidget);
      await tap(tester, 'Undo');
      expect(button('Food, Spent'), findsOneWidget);
      expect(button('0 of 5 answered'), findsOneWidget);
    });

    testWidgets('two answers can be swiped: right is the first, left the second', (tester) async {
      await open(tester, 'Paid twice');
      await swipe(tester, 60);
      expect(button('0 of 5 answered'), findsOneWidget, reason: 'a short pull changes nothing');
      await swipe(tester, 250);
      expect(words('Kept as two entries'), findsOneWidget);
      await tap(tester, 'Undo');
      await swipe(tester, -250);
      expect(words('Merged into one'), findsOneWidget);
    });

    testWidgets('more answers are tapped, and the list is back after the last one', (tester) async {
      await open(tester, 'Where did it go');
      await swipe(tester, 300);
      expect(button('0 of 5 answered'), findsOneWidget);
      await tap(tester, 'Food, Spent');
      await tap(tester, RegExp('^Just one'));
      await tap(tester, 'Later');
      await tap(tester, RegExp('^Household'));
      await tap(tester, RegExp('^Yes'));
      expect(find.text('Did you move this to yourself?'), findsOneWidget, reason: 'what was left for later');
      await tap(tester, RegExp('^Yes'));
      expect(words('Inbox'), findsOneWidget);
      expect(button('Undo'), findsNWidgets(5));
    });

    testWidgets('a category that isn’t chosen leaves the question open', (tester) async {
      await open(tester, 'Moved to yourself');
      await swipe(tester, -250);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(button('0 of 5 answered'), findsOneWidget);
    });

    testWidgets('what happened is behind a tap, and opens the payment', (tester) async {
      await open(tester, 'For Sultan');
      await tap(tester, 'What happened');
      expect(button('Someone, +৳600, 17 Dec, 6:02 pm'), findsOneWidget);
      await tester.tap(button('Sultan’s Dine, −৳1,200, 16 Dec, 9:10 pm'));
      await tester.pumpAndSettle();
      expect(button(RegExp('^Paid back by friends')), findsOneWidget);
    });

    testWidgets('one person can be left out of a shared bill', (tester) async {
      await open(tester, 'Shared', questions: [sharedDinner(dinner())]);
      expect(words('৳900 back'), findsOneWidget);
      await tap(tester, RegExp('^Colleague 3'));
      expect(words('৳600 back'), findsOneWidget);
      expect(words('৳600 yours'), findsOneWidget);
      await tap(tester, RegExp('^Yes'));
      expect(find.text('Took off ৳600'), findsOneWidget);
    });

    test('the one left out is money in, and Undo brings all back', () {
      final question = sharedDinner(dinner());
      final start = _with(questions: [question]);
      final answer = question.answers.first.without([question.parts.last]);
      final after = start.withAnswer(question.id, answer);
      expect(_spent(after), _spent(start) - taka(600));
      expect(after.entries.last.id, question.parts.last.id);
      expect(after.withoutAnswer(question.id).entries, start.entries);
    });

    testWidgets('a card that went up asks which purchase came back', (tester) async {
      final purchases = [...december.entries.where((e) => e.account == 'BRAC card' && e.amount >= taka(1150)).take(2)];
      await open(tester, 'Card went up', questions: [cardWentUp(purchases)]);
      await tap(tester, RegExp('^Refund'));
      await tester.tap(button(RegExp('^${purchases.first.name}')).last);
      await tester.pumpAndSettle();
      expect(find.textContaining('${purchases.first.name}, now'), findsOneWidget);
    });
  });

  group('the question page', () {
    testWidgets('a tap on a bar opens that question', (tester) async {
      await openApp(tester);
      await _openInbox(tester);
      await tap(tester, RegExp('^Paid twice'));
      final bars = tester.getRect(find.bySemanticsLabel(RegExp(r'^\d+ of 5 answered$')));
      String title() => tester
          .widget<Text>(
            find
                .descendant(
                  of: find.byWidgetPredicate((w) => w is Semantics && w.properties.header == true),
                  matching: find.byType(Text),
                )
                .last,
          )
          .data!;
      Future<String> tapBar(int i) async {
        await tester.tapAt(Offset(bars.left + bars.width * (i + 0.5) / 5, bars.center.dy));
        await tester.pumpAndSettle();
        return title();
      }

      final first = await tapBar(0);
      final last = await tapBar(4);
      expect(last, isNot(first));
      expect(await tapBar(0), first, reason: 'the bars keep their order');
    });

    testWidgets('a shop question says which message it came from, and opens it', (tester) async {
      final shop = december.entries.firstWhere((e) => e.name == 'M S Enterprise');
      final withMessage = Entry(
        id: shop.id,
        kind: shop.kind,
        day: shop.day,
        name: shop.name,
        category: shop.category,
        amount: shop.amount,
        account: shop.account,
        source: EntrySource.sms,
        messages: const ['m1'],
      );
      await openApp(
        tester,
        data: december.copyWith(entries: [for (final e in december.entries) e.id == shop.id ? withMessage : e]),
      );
      await _openInbox(tester);
      await tap(tester, RegExp('^M S Enterprise'));
      await tap(tester, RegExp('^From an SMS'));
      expect(find.text('Why this entry'), findsOneWidget);
    });
  });

  group('sorting shops', () {
    final names = ['Sample Pharmacy', 'M S Example', 'Sample Grill', 'M S Example', 'A', 'B', 'C'];
    final unsorted = december.copyWith(
      questions: const [],
      entries: [
        for (final (i, name) in names.indexed)
          Entry(
            id: 'u$i',
            kind: EntryKind.spent,
            day: december.today,
            name: name,
            category: 'Not sorted',
            amount: taka(100 * (i + 1)),
            account: 'BRAC card',
            source: EntrySource.email,
          ),
      ],
    );

    test('lists each shop once, the biggest first', () {
      final shops = unsorted.unsortedShops;
      expect([for (final shop in shops) shop.name], ['C', 'M S Example', 'B', 'A', 'Sample Grill', 'Sample Pharmacy']);
      expect(shops[1].amount, taka(600));
    });

    testWidgets('"Pick categories" in "Finish setting up" gives every entry of a shop its category', (tester) async {
      await openApp(tester, data: unsorted);
      await tap(tester, 'Settings and your account');
      await tap(tester, RegExp('^Inbox'));
      expect(button(RegExp('^What was')), findsNothing, reason: 'six shops wait for "Pick categories"');
      await tap(tester, RegExp('^Finish setting up'));
      await tap(tester, RegExp('^Pick categories, 6 shops'));
      await scrollTo(tester, button('Save 2 shops'));
      expect(button('Save 2 shops'), findsOneWidget, reason: 'only guesses from the name');
      await tap(tester, RegExp('^M S Example'));
      await tester.tap(button('Household'));
      await tester.pumpAndSettle();
      await scrollTo(tester, button('Save 3 shops'));
      await tap(tester, 'Save 3 shops');
      expect(button(RegExp('^M S Example')), findsNothing);
      expect(button(RegExp('^A, Choose')), findsOneWidget);
    });

    testWidgets('several picked shops get one category, saved with the button', (tester) async {
      await openApp(tester, data: unsorted);
      await tap(tester, 'Settings and your account');
      await tap(tester, RegExp('^Inbox'));
      await tap(tester, RegExp('^Finish setting up'));
      await tap(tester, RegExp('^Pick categories, 6 shops'));
      await tap(tester, 'Select');
      await tap(tester, RegExp('^A, Choose'));
      await tap(tester, RegExp('^B, Choose'));
      await tap(tester, 'Give them one category');
      await tester.tap(button('Household'));
      await tester.pumpAndSettle();
      expect(button(RegExp('^A, Household')), findsOneWidget);
      expect(button(RegExp('^B, Household')), findsOneWidget);
      await scrollTo(tester, button('Save 4 shops'));
      await tap(tester, 'Save 4 shops');
      expect(button(RegExp('^A, ')), findsNothing);
    });
  });

  group('nothing runs out of space', () {
    for (final look in [LookName.sumbeam, LookName.bold]) {
      for (final (size, scale) in windows) {
        testWidgets('${look.name}, ${size.width.round()} wide, text $scale times as large', (tester) async {
          await openApp(tester, data: crowded, look: look, size: size, textScale: scale);
          await _openInbox(tester);
          final first = button(RegExp('^What is a shop with a very long name number 0[?]'));
          await tester.scrollUntilVisible(first, 150, scrollable: find.byType(Scrollable).first);
          await tap(tester, RegExp('^What is a shop with a very long name number 0[?]'));
          await tap(tester, 'Yes, it was a transfer');
        });
        testWidgets('${look.name}, each question, ${size.width.round()} wide, text $scale times', (tester) async {
          final dinner = december.entries.firstWhere((e) => e.name == 'Sultan’s Dine').id;
          final all = [sharedDinner(dinner), cardWentUp(december.entries.take(5).toList()), ...december.questions];
          await openApp(
            tester,
            data: _with(questions: [...all, ...rareQuestions]),
            look: look,
            size: size,
            textScale: scale,
          );
          await _openInbox(tester);
          await tap(tester, RegExp('^Shared'));
          for (var i = 0; i < 7; i++) {
            for (final history in ['Before and after', 'What happened']) {
              if (button(history).evaluate().isEmpty) continue;
              await tap(tester, history);
              await tester.tapAt(const Offset(5, 5));
              await tester.pumpAndSettle();
            }
            await tap(tester, 'Later');
          }
        });
      }
    }
  });

  testWidgets('everything tappable is large enough and has a name', (tester) async {
    await openApp(tester);
    await _openInbox(tester);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    for (final first in ['Where did it go', 'For Sultan']) {
      await tap(tester, RegExp('^$first'));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await tap(tester, 'Back');
    }
  });
}
