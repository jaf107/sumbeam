import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/look/looks.dart';

import 'support.dart';

/// One that was merged a while ago.
const _card = Account(
  name: 'Bank A',
  key: 'a',
  kind: AccountKind.bank,
  amount: 50000,
  updatedBy: UpdatedBy.email,
  endings: ['1111'],
  found: Found(emails: 14),
  merged: [
    Account(name: 'Bank A', key: 'b', kind: AccountKind.bank, amount: null, endings: ['2222'], found: Found(emails: 9)),
  ],
);

Future<void> _type(WidgetTester tester, String digits) async {
  for (final digit in digits.split('')) {
    await tester.tap(button(digit));
  }
  await tester.pumpAndSettle();
}

Future<void> _erase(WidgetTester tester, int times) async {
  for (var i = 0; i < times; i++) {
    await tester.tap(button('Erase'));
  }
}

Future<void> top(WidgetTester tester) async {
  await tester.drag(find.byType(Scrollable).last, const Offset(0, 3000));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);
  WidgetController.hitTestWarningShouldBeFatal = true;

  Future<void> openAccounts(WidgetTester tester) => tap(tester, 'Accounts');

  testWidgets('shows what you have, owe and invested', (tester) async {
    await openApp(tester);
    await openAccounts(tester);
    for (final text in ['৳1,25,500', 'You owe', '৳28,000', 'Invested', '৳2,32,400', '৳86,400']) {
      expect(words(text), findsOneWidget, reason: text);
    }
    expect(find.text('৳640 not explained yet'), findsOneWidget);
  });

  testWidgets('counting less cash adds the difference as spending, and Undo takes it back', (tester) async {
    await openApp(tester);
    await openAccounts(tester);
    await tap(tester, RegExp('^Cash,'));
    await tap(tester, 'Count it again');
    await _erase(tester, 4);
    await _type(tester, '4000');
    await tap(tester, 'Save');
    expect(find.text('৳200 less than expected'), findsOneWidget);
    await tester.tap(button('Yes, add it as cash spending'));
    await tester.pumpAndSettle();
    await tester.tap(button('Transport'));
    await tester.pumpAndSettle();
    expect(find.text('৳200 added as Transport'), findsOneWidget);
    expect(words('Cash spending'), findsOneWidget);
    expect(words('৳4,000'), findsOneWidget);
    await tester.tap(button('Undo'));
    await tester.pumpAndSettle();
    expect(words('Cash spending'), findsNothing);
  });

  testWidgets('a computer keyboard can type an amount', (tester) async {
    await openApp(tester);
    await openAccounts(tester);
    await tap(tester, RegExp('^BRAC Bank,'));
    await tap(tester, 'Correct the balance');
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit7);
    await tester.pumpAndSettle();
    expect(words('৳86,407'), findsOneWidget);
  });

  testWidgets('a card is closed on a day, opened again, and Undo works for both', (tester) async {
    await openApp(tester);
    await openAccounts(tester);
    await tap(tester, RegExp('^BRAC card,'));
    await scrollTo(tester, button('Close this card'));
    await tap(tester, 'Close this card');
    expect(find.textContaining('Close BRAC card?', findRichText: true), findsOneWidget);
    expect(words('You still owe ৳18,640.'), findsOneWidget);
    expect(words('25 December'), findsOneWidget);
    await tap(tester, 'Close it');
    expect(find.text('BRAC card closed'), findsOneWidget);
    await top(tester);
    expect(words('Closed 25 December'), findsWidgets);
    expect(words('Annual fee'), findsNothing);
    expect(button('I paid this'), findsOneWidget);
    await tester.tap(button('Undo'));
    await tester.pumpAndSettle();
    await top(tester);
    expect(words('Closed 25 December'), findsNothing);
    await scrollTo(tester, button('Close this card'));
    await tap(tester, 'Close this card');
    await tap(tester, 'Close it');
    await scrollTo(tester, button('Open this card'));
    await tap(tester, 'Open this card');
    expect(find.text('BRAC card open again'), findsOneWidget);
    await top(tester);
    expect(words('Closed 25 December'), findsNothing);
    await tester.tap(button('Undo'));
    await tester.pumpAndSettle();
    await top(tester);
    expect(words('Closed 25 December'), findsWidgets);
  });

  testWidgets('a closed card stays in what is owed until ৳0, then is under Closed cards', (tester) async {
    await openApp(
      tester,
      data: withClosedCard.copyWith(
        accounts: [
          ...withClosedCard.accounts,
          Account(name: 'Owing card', kind: AccountKind.card, amount: 320000, closedOn: day(2026, 12, 20)),
          Account(name: 'Extra card', kind: AccountKind.card, amount: -50000, closedOn: day(2026, 12, 21)),
        ],
      ),
    );
    await openAccounts(tester);
    expect(button(RegExp('^Owing card, Closed 20 December')), findsOneWidget);
    expect(button(RegExp('^Extra card, Extra, ৳500')), findsOneWidget);
    expect(button(RegExp('^Old card')), findsNothing);
    // ৳18,640 and ৳9,360 on the open cards and ৳3,200 on the closed one. The extra lowers nothing.
    expect(words('৳31,200'), findsOneWidget);
    await tap(tester, 'Closed cards');
    expect(button(RegExp('^Old card, Closed 2 March')), findsOneWidget);
  });

  testWidgets('a card is paid from an account', (tester) async {
    await openApp(tester);
    await openAccounts(tester);
    await tap(tester, RegExp('^BRAC card,'));
    // The bill card says when it is due, so the subtitle doesn't (CC21). The Limit card shows what is left.
    expect(find.textContaining('due on 5 January'), findsNothing);
    expect(words('৳1,81,360 left'), findsOneWidget);
    await tap(tester, 'I paid this');
    await tester.tap(button('BRAC Bank'));
    await tester.pumpAndSettle();
    expect(words('Paid in full'), findsOneWidget);
    expect(words('৳3,240'), findsWidgets);
    await scrollTo(tester, button(RegExp('^BRAC card bill.*৳15,400')));
  });

  testWidgets('sliding a row shows Remove, which asks about the entries', (tester) async {
    await openApp(tester);
    await openAccounts(tester);
    await tester.drag(button(RegExp('^Cash,')), const Offset(-120, 0));
    await tester.pumpAndSettle();
    await tester.tap(button('Remove Cash'));
    await tester.pumpAndSettle();
    await tester.tap(button('Remove it, keep its entries'));
    await tester.pumpAndSettle();
    expect(find.text('Cash removed'), findsOneWidget);
    expect(button(RegExp('^Cash,')), findsNothing);
    await tester.tap(button('Undo'));
    await tester.pumpAndSettle();
    expect(button(RegExp('^Cash,')), findsOneWidget);
  });

  testWidgets('an account gets another name on its own page, and Undo gives the old one back', (tester) async {
    await openApp(tester);
    await openAccounts(tester);
    await tap(tester, RegExp('^BRAC Bank,'));
    await scrollTo(tester, button(RegExp('^Edit this account')));
    await tap(tester, RegExp('^Edit this account'));
    await tester.enterText(find.byType(EditableText).first, 'Salary account');
    await tester.pumpAndSettle();
    await tap(tester, 'Save');
    await tester.drag(find.byType(Scrollable).last, const Offset(0, 2000));
    await tester.pumpAndSettle();
    expect(find.text('Salary account'), findsWidgets);
    expect(find.text('BRAC Bank'), findsNothing);
    await tester.tap(button('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('BRAC Bank'), findsWidgets);
  });

  testWidgets('an account that is there twice is merged, and Undo separates them', (tester) async {
    await openApp(tester);
    await openAccounts(tester);
    await tap(tester, RegExp('^Trust Bank,'));
    await scrollTo(tester, button(RegExp('^Edit this account')));
    await tap(tester, RegExp('^Edit this account'));
    await tap(tester, RegExp('^Merge with another account'));
    await tester.tap(button(RegExp('^BRAC Bank')).last);
    await tester.pumpAndSettle();
    expect(find.text('Trust Bank is now part of BRAC Bank'), findsOneWidget);
    expect(words('Trust Bank'), findsNothing);
    expect(words('BRAC Bank'), findsWidgets, reason: 'the page now shows the account it is part of');
    await tester.tap(button('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Trust Bank'), findsWidgets);
  });

  testWidgets('a merged account can be separated at any later time', (tester) async {
    await openApp(tester, data: december.copyWith(accounts: const [_card]));
    await openAccounts(tester);
    await tap(tester, RegExp('^Bank A, Ending 1111 and 2222, in 23 emails'));
    await scrollTo(tester, button(RegExp('^Edit this account')));
    await tap(tester, RegExp('^Edit this account'));
    expect(button('Separate Ending 1111'), findsNothing);
    await tap(tester, 'Separate Ending 2222');
    expect(find.text('Bank A 2222 is on its own again'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(button(RegExp('^Bank A, Ending 1111, in 14 emails')), findsOneWidget);
    expect(button(RegExp('^Bank A 2222, Ending 2222. No amount yet')), findsOneWidget);
    await tester.tap(button('Undo'));
    await tester.pumpAndSettle();
    expect(button(RegExp('^Bank A, Ending 1111 and 2222')), findsOneWidget);
  });

  testWidgets('the edit page fits every window', (tester) async {
    for (final (size, textScale) in windows) {
      await openApp(tester, size: size, textScale: textScale);
      await openAccounts(tester);
      await tap(tester, RegExp('^BRAC card,'));
      await scrollTo(tester, button(RegExp('^Edit this account')));
      await tap(tester, RegExp('^Edit this account'));
      await tap(tester, RegExp('^Merge with another account'));
      await tester.pumpWidget(const SizedBox());

      await openApp(
        tester,
        data: december.copyWith(accounts: const [_card]),
        size: size,
        textScale: textScale,
      );
      await openAccounts(tester);
      await tap(tester, RegExp('^Bank A,'));
      await scrollTo(tester, button(RegExp('^Edit this account')));
      await tap(tester, RegExp('^Edit this account'));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('an account and an investment can be added', (tester) async {
    await openApp(tester);
    await openAccounts(tester);
    await tap(tester, RegExp('^Add an account'));
    await tester.enterText(find.byType(EditableText).first, 'cash');
    await tester.pumpAndSettle();
    expect(find.text('You already have an account with this name.'), findsOneWidget);
    await tester.enterText(find.byType(EditableText).first, 'City Bank');
    await tester.pumpAndSettle();
    await tester.tap(button('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Without City Bank'), findsOneWidget);

    await tap(tester, RegExp('^Add an investment'));
    await tester.enterText(find.byType(EditableText), 'Gold');
    await tester.pumpAndSettle();
    await tester.tap(button('Next, the amount'));
    await tester.pumpAndSettle();
    await _type(tester, '9000');
    await tester.tap(button('Save'));
    await tester.pumpAndSettle();
    expect(words('Gold'), findsOneWidget);
    expect(words('৳2,41,400'), findsOneWidget);
  });

  testWidgets('a provident fund is added from its statement, and each salary since then adds to it', (tester) async {
    await openApp(tester);
    await openAccounts(tester);
    await tap(tester, RegExp('^Add an investment'));
    await tap(tester, 'PF');
    expect(find.text('Provident fund'), findsOneWidget, reason: 'the empty name box is filled in');
    expect(find.text('Taken from your salary before it reaches you.'), findsOneWidget);
    await tester.tap(button('Next, the amount'));
    await tester.pumpAndSettle();
    expect(find.text('From your last statement.'), findsOneWidget);
    await _type(tester, '100000');
    await tester.tap(button('Save'));
    await tester.pumpAndSettle();
    await tap(tester, 'November');
    expect(find.text('Your share plus your employer’s.'), findsOneWidget);
    await _type(tester, '5000');
    await tester.tap(button('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Provident fund added'), findsOneWidget, reason: 'no day is asked: the salary is tracked');
    await tester.tap(button(RegExp('^Provident fund')).first);
    await tester.pumpAndSettle();
    expect(words('৳1,05,000'), findsWidgets, reason: 'the December salary added ৳5,000');
    expect(find.text('From your salary'), findsOneWidget);
    expect(find.text('With your salary'), findsOneWidget);
    await tap(tester, RegExp('^Stop adding each month'));
    expect(find.text('Nothing more is added to Provident fund'), findsOneWidget);
    expect(button(RegExp('^Stop adding each month')), findsNothing);
    expect(button('It paid out'), findsOneWidget, reason: 'the payout counts only its profit as income');
    await tap(tester, 'Undo');
    expect(button(RegExp('^Stop adding each month')), findsOneWidget);
  });

  testWidgets('a card is picked from the list of banks, and the rest of what was typed names the card', (tester) async {
    await openApp(tester);
    await openAccounts(tester);
    await tap(tester, RegExp('^Add an account'));
    await tap(tester, 'Credit card');
    await tester.enterText(find.byType(EditableText).first, 'BRAC Visa Signature');
    await tester.pumpAndSettle();
    await tap(tester, 'BRAC Bank');
    await tester.tap(button('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Visa Signature'), findsWidgets);
    await tester.tap(button('Add'));
    await tester.pumpAndSettle();
    expect(find.text('BRAC Bank Visa Signature added'), findsOneWidget);
  });

  testWidgets('a card page goes back to the bank, keeps its number out, and can be not sure', (tester) async {
    await openApp(tester);
    await openAccounts(tester);
    await tap(tester, RegExp('^Add an account'));
    await tap(tester, 'Credit card');
    await tester.enterText(find.byType(EditableText).first, 'visa');
    await tester.pumpAndSettle();
    expect(find.text('Visa is the card type. Which bank gave it?'), findsOneWidget);
    await tester.enterText(find.byType(EditableText).first, 'City 12345');
    await tester.pumpAndSettle();
    expect(find.text('Take out the number. Just a name is enough.'), findsOneWidget);
    await tester.tap(button('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Which card?'), findsNothing);
    await tester.enterText(find.byType(EditableText).first, 'City');
    await tester.pumpAndSettle();
    await tap(tester, 'City Bank');
    await tester.tap(button('Next'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Which bank gave the card?'), findsWidgets);
    await tester.tap(button('Next'));
    await tester.pumpAndSettle();
    await tap(tester, 'Not sure which card');
    expect(find.text('City Bank credit card added'), findsOneWidget);
  });

  testWidgets('back closes the page before it leaves the app', (tester) async {
    await openApp(tester);
    await openAccounts(tester);
    await tap(tester, RegExp('^Trust Bank,'));
    expect(words('This account'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(words('You owe'), findsOneWidget);
  });

  group('nothing runs out of space', () {
    for (final look in [LookName.sumbeam, LookName.bold]) {
      for (final (size, scale) in windows) {
        testWidgets('${look.name}, ${size.width.round()} wide, text $scale times as large', (tester) async {
          await openApp(tester, look: look, size: size, textScale: scale);
          await openAccounts(tester);
          await tap(tester, RegExp('^BRAC card,'));
          await tap(tester, 'Correct it');
          await tester.tap(button('Close'));
          await tester.pumpAndSettle();
          await tap(tester, 'I paid this');
          await tester.tapAt(const Offset(5, 5));
          await tester.pumpAndSettle();
          await tester.tap(button('Back'));
          await tester.pumpAndSettle();
          await tap(tester, RegExp('^IDLC mutual fund,'));
          await tester.tap(button('Back'));
          await tester.pumpAndSettle();
          await tap(tester, RegExp('^Add an account'));
        });
      }
    }
  });

  testWidgets('everything tappable is large enough and has a name', (tester) async {
    await openApp(tester);
    await openAccounts(tester);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await tap(tester, RegExp('^BRAC card,'));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await tap(tester, 'Correct it');
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  });
}
