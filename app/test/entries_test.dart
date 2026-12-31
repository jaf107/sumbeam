import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/entries/new_entry.dart';
import 'package:sumbeam/look/looks.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/money/taka.dart';

import 'support.dart';

int _in(MyMoney money, String account) => money.accountCalled(account)!.amount!;

Future<void> _press(WidgetTester tester, Pattern label) async {
  await tester.tap(button(label));
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String digits) async {
  for (final digit in digits.split('')) {
    await tester.tap(button(digit));
  }
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);
  WidgetController.hitTestWarningShouldBeFatal = true;

  group('a new entry', () {
    final start = NewEntry.startingWith(december);

    test('starts with cash, today', () {
      expect(start.account, 'Cash');
      expect(start.day, december.today);
      expect(start.isReady, isFalse);
    });

    test('says what happens to the account', () {
      expect(start.withAmount(taka(200)).help(december), ('৳4,000 in Cash after this.', false));
      expect(start.withAmount(taka(5000)).help(december), ('That’s more than the ৳4,200 in Cash.', true));
      final onCard = start.withAccounts(from: 'EBL card').withAmount(taka(100));
      expect(onCard.help(december), ('You’ll owe ৳9,460 on EBL card.', false));
    });

    test('warns about the same amount on the same day', () {
      final (text, isWarning) = start.withAmount(taka(1860)).help(december);
      expect(text, contains('Shwapno'));
      expect(isWarning, isTrue);
    });

    test('never moves money from an account to itself', () {
      final moved = start.copyWith(kind: EntryKind.moved).withAccounts(from: start.toAccount);
      expect(moved.account, isNot(moved.toAccount));
      expect(moved.toAccount, 'Cash');
    });

    test('needs an account', () {
      final none = NewEntry.startingWith(empty).withAmount(taka(100));
      expect(none.isReady, isFalse);
      expect(none.help(empty).$2, isTrue);
    });
  });

  group('changing an entry', () {
    final typed = december.entries.firstWhere((e) => e.wasTyped);
    final read = december.entries.firstWhere((e) => e.kind == EntryKind.spent && e.account == 'BRAC card');

    test('a typed one changes its account, a bank’s one does not', () {
      final more = typed.copyWith(amount: typed.wholeAmount + taka(100));
      expect(_in(december.withChanged(typed, more), 'Cash'), taka(4100));
      expect(_in(december.withoutEntry(typed), 'Cash'), taka(4200) + typed.amount);
      expect(_in(december.withoutEntry(read), 'BRAC card'), _in(december, 'BRAC card'));
    });

    test('only the person’s own share counts', () {
      final shared = read.copyWith(paidBack: taka(600));
      expect(shared.amount, read.amount - taka(600));
      expect(shared.wholeAmount, read.wholeAmount);
    });

    test('spending can become a move and back', () {
      final moved = read.copyWith(kind: EntryKind.moved, category: 'Transfer', toAccount: 'Cash');
      expect(moved.asSpending(category: 'Other').toAccount, isNull);
    });
  });

  testWidgets('cash spending is added and shows on Home', (tester) async {
    await openApp(tester);
    await _press(tester, 'Add an entry');
    await _type(tester, '350');
    await _press(tester, RegExp('^Category'));
    await _press(tester, 'Transport');
    await _press(tester, RegExp('^Date'));
    await _press(tester, '24 December');
    await tester.enterText(find.byType(EditableText), 'Rickshaw');
    await tester.pumpAndSettle();
    await _press(tester, 'Save');
    expect(find.text('Added ৳350 to Transport'), findsOneWidget);
    expect(words('৳43,900'), findsOneWidget);
    expect(words('৳1,25,150'), findsOneWidget);
    await _press(tester, 'Undo');
    expect(words('৳43,550'), findsOneWidget);
  });

  testWidgets('a category is changed, and remembered for that shop', (tester) async {
    await openApp(tester);
    await tap(tester, 'Activity');
    await tap(tester, RegExp('^M S Enterprise'));
    await scrollTo(tester, words('One entry from 2 messages'));
    expect(words('One entry from 2 messages'), findsOneWidget);
    await scrollTo(tester, button(RegExp('^Category')));
    await tap(tester, RegExp('^Category'));
    await _press(tester, 'Household');
    expect(find.text('New M S Enterprise entries will be Household'), findsOneWidget);
    expect(button('Category, Household'), findsOneWidget);

    await _press(tester, 'Add an entry');
    await tester.enterText(find.byType(EditableText), 'M S Enterprise');
    await tester.pumpAndSettle();
    expect(button('Category, Household'), findsOneWidget);
  });

  testWidgets('what friends paid back can’t be more than it cost', (tester) async {
    await openApp(tester);
    await tap(tester, 'Activity');
    await tap(tester, RegExp('^Shwapno, Food, ৳1,860'));
    await tap(tester, RegExp('^Paid back'));
    await _type(tester, '2000');
    expect(find.text('That’s more than the ৳1,860 you paid.'), findsOneWidget);
    await _press(tester, 'Save');
    await _press(tester, 'Erase');
    await _press(tester, 'Save');
    expect(button('Paid back by friends, ৳200'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).last, const Offset(0, 2000));
    await tester.pumpAndSettle();
    expect(words('৳1,660'), findsOneWidget);
  });

  testWidgets('an entry is split, noted and deleted', (tester) async {
    await openApp(tester);
    await tap(tester, 'Activity');
    await tap(tester, RegExp('^Shwapno, Food, ৳1,860'));
    await tap(tester, RegExp('^Note'));
    await tester.enterText(find.byType(EditableText), 'For the party');
    await _press(tester, 'Save');
    expect(find.text('For the party'), findsOneWidget);
    await tap(tester, 'Not the same, make two entries');
    expect(words('Where this came from'), findsOneWidget);
    await tap(tester, RegExp('^Delete this entry'));
    expect(find.text('Shwapno deleted'), findsOneWidget);
    expect(button(RegExp('^Shwapno, Food, ৳1,860')), findsOneWidget);
  });

  group('nothing runs out of space', () {
    for (final look in [LookName.sumbeam, LookName.bold]) {
      for (final (size, scale) in windows) {
        testWidgets('${look.name}, ${size.width.round()} wide, text $scale times as large', (tester) async {
          await openApp(tester, look: look, size: size, textScale: scale);
          await tap(tester, 'Activity');
          await tester.scrollUntilVisible(
            button(RegExp('^Shwapno, Food, ৳1,860')),
            150,
            scrollable: find.byType(Scrollable).first,
          );
          await tap(tester, RegExp('^Shwapno, Food, ৳1,860'));
          await scrollTo(tester, button(RegExp('^Date')));
          await tap(tester, RegExp('^Date'));
          await tester.tapAt(const Offset(5, 5));
          await tester.pumpAndSettle();
          await _press(tester, 'Add an entry');
          await _type(tester, '99999999');
          await tap(tester, 'Moved');
        });
      }
    }
  });

  testWidgets('everything tappable is large enough and has a name', (tester) async {
    await openApp(tester);
    await _press(tester, 'Add an entry');
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await _press(tester, RegExp('^Date'));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  });
}
