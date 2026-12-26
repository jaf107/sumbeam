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
      expect(open.firstWhere((q) => q.id == 'friend').answers.single.name, 'No, money in');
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
    expect(words('5 to confirm. ৳21,700 isn’t in your totals yet.'), findsOneWidget);
    await tester.tap(button('Shopping').first);
    await tester.pumpAndSettle();
    expect(find.text('Counted as Shopping'), findsOneWidget);
    expect(words('4 to confirm. ৳21,060 isn’t in your totals yet.'), findsOneWidget);
    await tap(tester, 'Undo');
    expect(words('5 to confirm. ৳21,700 isn’t in your totals yet.'), findsOneWidget);
    await tap(tester, 'Two payments');
    await tap(tester, 'Accounts');
    await _openInbox(tester);
    expect(find.text('৳460 twice at North End'), findsNothing);
  });

  testWidgets('“Other” asks for a category', (tester) async {
    await openApp(tester);
    await _openInbox(tester);
    await tap(tester, 'No');
    await tester.tap(button('Family'));
    await tester.pumpAndSettle();
    expect(find.text('Counted as Family'), findsOneWidget);
  });

  testWidgets('shows the messages behind a question', (tester) async {
    await openApp(tester);
    await _openInbox(tester);
    await tap(tester, RegExp('^৳460 twice'));
    expect(button('Email from BRAC Bank, 8:41:05 pm, ৳460'), findsOneWidget);
    await tester.tap(button('Close'));
    await tester.pumpAndSettle();
  });

  testWidgets('an account says what waits, until it is answered', (tester) async {
    await openApp(tester);
    await tap(tester, 'Accounts');
    await tap(tester, RegExp('^bKash,'));
    await tap(tester, RegExp('^৳640 not explained yet'));
    await tester.tap(button('Food').first);
    await tester.pumpAndSettle();
    await tap(tester, 'Accounts');
    expect(find.text('৳640 not explained yet'), findsNothing);
  });

  testWidgets('an unclear amount is typed', (tester) async {
    await openApp(tester, data: _with(questions: rareQuestions));
    await _openInbox(tester);
    await tap(tester, 'Type the amount');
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
    expect(words('2 to confirm.'), findsOneWidget);
    await tap(tester, 'Yes, ৳4,200');
    await tap(tester, 'Still the same');
    expect(words('Nothing to confirm'), findsOneWidget);
  });

  group('filters', () {
    testWidgets('narrow the list down, one at a time, and swiping follows', (tester) async {
      await openApp(tester);
      await _openInbox(tester);
      await tap(tester, 'Money out, 3');
      expect(find.text('Did you move ৳20,000 to yourself?'), findsNothing);
      expect(find.text('৳460 twice at North End'), findsOneWidget);
      await tap(tester, 'Swipe');
      expect(words('1 of 3'), findsOneWidget);
      await tap(tester, 'Back');
      await tap(tester, 'Transfers, 1');
      expect(find.text('Did you move ৳20,000 to yourself?'), findsOneWidget);
      expect(find.text('৳460 twice at North End'), findsNothing);
      await tap(tester, 'Yes, transfer');
      expect(find.text('Moved, not spent'), findsOneWidget, reason: 'it can still be undone');
      await tap(tester, 'All, 4');
      expect(find.text('৳460 twice at North End'), findsOneWidget);
    });

    testWidgets('one account, and back to all', (tester) async {
      await openApp(tester);
      await _openInbox(tester);
      await tap(tester, 'Account');
      await tester.tap(button('bKash').last);
      await tester.pumpAndSettle();
      expect(find.text('৳640 left bKash'), findsOneWidget);
      expect(find.text('What is M S Enterprise?'), findsNothing);
      await tap(tester, 'bKash, 2');
      await tap(tester, 'All accounts');
      expect(find.text('৳460 twice at North End'), findsOneWidget);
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
      expect(find.text('Did you move ৳20,000 to yourself?'), findsOneWidget);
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

  group('swiping', () {
    Future<void> openSwipe(WidgetTester tester) async {
      await openApp(tester);
      await _openInbox(tester);
      await tap(tester, 'Swipe');
    }

    Future<void> swipe(WidgetTester tester, double distance) async {
      await tester.dragFrom(const Offset(195, 250), Offset(distance, 0));
      await tester.pumpAndSettle();
    }

    testWidgets('right is the first answer, left the second, and Undo goes back', (tester) async {
      await openSwipe(tester);
      expect(words('1 of 5'), findsOneWidget);
      await tap(tester, 'Not sure');
      expect(find.text('Left in your Inbox'), findsOneWidget);
      await swipe(tester, 250);
      expect(find.text('Kept as two entries'), findsOneWidget);
      await tap(tester, 'Undo');
      await swipe(tester, -250);
      expect(find.text('Merged into one'), findsOneWidget);
      expect(words('3 of 5'), findsOneWidget);
    });

    testWidgets('a short pull changes nothing', (tester) async {
      await openSwipe(tester);
      await tap(tester, 'Not sure');
      await swipe(tester, 60);
      expect(words('2 of 5'), findsOneWidget);
    });

    testWidgets('three answers are tapped, and the end says what is left', (tester) async {
      await openSwipe(tester);
      await swipe(tester, 300);
      expect(words('1 of 5'), findsOneWidget);
      await tap(tester, 'Food');
      await tap(tester, 'Just one');
      await tap(tester, 'Yes, transfer');
      await tap(tester, 'Shopping');
      await tap(tester, 'Not sure');
      expect(words('1 question is still in your Inbox.'), findsOneWidget);
      await tap(tester, 'Back to Inbox');
      expect(words('1 to confirm. ৳600 isn’t in your totals yet.'), findsOneWidget);
    });

    testWidgets('a category that isn’t chosen leaves the card in place', (tester) async {
      await openSwipe(tester);
      await tap(tester, 'Not sure');
      await tap(tester, 'Not sure');
      await swipe(tester, -250);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(words('3 of 5'), findsOneWidget);
      expect(tester.getCenter(find.text('Did you move ৳20,000 to yourself?')).dx, closeTo(195, 60));
    });
  });

  group('nothing runs out of space', () {
    for (final look in [LookName.sumbeam, LookName.bold]) {
      for (final (size, scale) in windows) {
        testWidgets('${look.name}, ${size.width.round()} wide, text $scale times as large', (tester) async {
          await openApp(tester, data: crowded, look: look, size: size, textScale: scale);
          await _openInbox(tester);
          await tap(tester, 'Swipe');
          await scrollTo(tester, button('Yes, it was a transfer'));
          await tap(tester, 'Yes, it was a transfer');
        });
      }
    }
  });

  testWidgets('everything tappable is large enough and has a name', (tester) async {
    await openApp(tester);
    await _openInbox(tester);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await tap(tester, 'Swipe');
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  });
}
