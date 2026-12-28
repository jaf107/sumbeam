import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/look/logos.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/money_store.dart';
import 'package:sumbeam/shared/account_icon.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);

  test('an account gets the logo of its own bank', () {
    const names = {
      'BRAC Bank': Logo.brac,
      'My BRAC card': Logo.brac,
      'bKash': Logo.bkash,
      'Nagad 2': Logo.nagad,
      'EBL card': Logo.ebl,
      'Eastern Bank PLC': Logo.ebl,
      'Trust Bank': Logo.trust,
      'City Bank savings': Logo.city,
      'The City Bank': Logo.city,
      'Mutual Trust Bank': Logo.mtb,
      'Rupali Bank, city branch': Logo.rupali,
      'Citibank card': Logo.citi,
      'Citizens Bank': Logo.citizens,
      'NRB Bank': Logo.nrb,
      'NRBC Bank': Logo.nrbc,
      'Standard Chartered': Logo.scb,
      'Dutch-Bangla Bank': Logo.dbbl,
      'AB Bank': Logo.ab,
      'Bank Asia': Logo.bankAsia,
      'HSBC': Logo.hsbc,
      'Modhumoti Bank': Logo.modhumoti,
      'National Bank': Logo.nbl,
      'SBAC Bank': Logo.sbac,
      'Union Bank': Logo.union,
      'Bangladesh Krishi Bank': Logo.bkb,
      'Rajshahi Krishi Unnayan Bank': Logo.rakub,
      'Commercial Bank of Ceylon': Logo.ceylon,
      'Dhaka Bank': Logo.dhaka,
      'Global Islami Bank': Logo.global,
      'Habib Bank': Logo.hbl,
      'Janata Bank': Logo.janata,
      'NCC Bank': Logo.ncc,
      'One Bank': Logo.one,
      'Shahjalal Islami Bank': Logo.sjibl,
      'Shimanto Bank': Logo.shimanto,
      'Social Islami Bank': Logo.sibl,
      'Standard Islami Bank': Logo.standard,
      'State Bank of India': Logo.sbi,
      'LankaBangla Finance': Logo.lankabangla,
      'Rocket': Logo.rocket,
      'Upay': Logo.upay,
      'tap': Logo.tap,
      'A tap at the shop': null,
      // Other companies with a word in common.
      'Trust Axiata Pay': Logo.tap,
      'Standard Bank': Logo.standard,
      'Islami Bank Bangladesh': Logo.ibbl,
      'Embraced': null,
      'Salary': null,
    };
    expect({for (final name in names.keys) name: Logo.of(name)}, names);
    expect(const Account(name: 'City cash', kind: AccountKind.cash, amount: 0).logo, null);
  });

  test('both pictures of every logo are there', () {
    for (final logo in Logo.values) {
      for (final file in [logo.picture, logo.shape]) {
        expect(File(file).existsSync(), isTrue, reason: file);
      }
    }
  });

  /// The pictures in sight, by file.
  List<String> pictures(WidgetTester tester) => [
    for (final image in tester.widgetList<Image>(find.byType(Image))) (image.image as AssetImage).assetName,
  ];

  Future<void> openIcons(WidgetTester tester, {Size size = const Size(390, 844), double textScale = 1}) async {
    await openApp(tester, size: size, textScale: textScale);
    await tap(tester, 'Settings and your account');
    await tap(tester, RegExp('^Appearance'));
    await scrollTo(tester, button(RegExp('^Account icons')));
    await tap(tester, RegExp('^Account icons'));
  }

  testWidgets('accounts show their logo, and the rest a simple icon', (tester) async {
    await openApp(tester);
    await tap(tester, 'Accounts');
    expect(pictures(tester), containsAll(['logos/brac.png', 'logos/trust.png', 'logos/bkash.png']));
    final cash = find.byWidgetPredicate((w) => w is AccountIcon && w.account.name == 'Cash');
    expect(find.descendant(of: cash, matching: find.byType(Image)), findsNothing);
  });

  testWidgets('logos can match the theme', (tester) async {
    await openIcons(tester);
    await tap(tester, 'My theme');
    expect(pictures(tester), everyElement(endsWith('_shape.png')));
  });

  testWidgets('one account gets its own colour, then a simple icon', (tester) async {
    await openIcons(tester);
    await tap(tester, 'I choose');
    await tap(tester, RegExp('^bKash'));
    await tap(tester, 'Brown');
    MoneyStore store() => MoneyScope.read(tester.element(find.byType(AccountIcon).first));
    expect(store().now.accountCalled('bKash')!.iconColour, 6);
    await tap(tester, 'Use a simple icon');
    expect(store().now.accountCalled('bKash')!.logo, null);
    expect(button('Brown'), findsNothing);
    await tap(tester, 'Use the logo');
    expect(store().now.accountCalled('bKash')!.logo, Logo.bkash);
    expect(store().now.accountCalled('bKash')!.iconColour, 6);
    await tap(tester, 'Done');
    expect(store().now.accountCalled('BRAC Bank')!.iconColour, december.accountCalled('BRAC Bank')!.iconColour);
  });

  test('an account keeps its logo and colour under another name and kind', () {
    final bkash = december.accountCalled('bKash')!.copyWith(iconColour: 6);
    final money = december.copyWith(accounts: [bkash]);
    final renamed = money.withEdited(bkash, name: 'Pocket money', kind: AccountKind.bank).accounts.single;
    expect((renamed.ownLogo, renamed.iconColour), (Logo.bkash, 6));
    final again = money.withEdited(bkash, name: 'Pocket money', kind: bkash.kind);
    expect(
      again.withEdited(again.accounts.single, name: 'Trust', kind: bkash.kind).accounts.single.ownLogo,
      Logo.trust,
    );
  });

  testWidgets('large text fits on a small phone', (tester) async {
    await openIcons(tester, size: const Size(320, 568), textScale: 2);
    await tap(tester, 'I choose');
    await tap(tester, RegExp('^bKash'));
    expect(tester.takeException(), null);
  });
}
