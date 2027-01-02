import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/accounts/my_photo_page.dart';
import 'package:sumbeam/lock/lock.dart';
import 'package:sumbeam/sync/hand_over.dart';
import 'package:sumbeam/sync/add_device.dart';
import 'package:sumbeam/inbox/todo_card.dart';
import 'package:sumbeam/made_up/made_up_server.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/settings/notices_page.dart';
import 'package:sumbeam/setup/device_kind.dart';
import 'package:sumbeam/kept/move_here.dart' show MoveHereRow;
import 'package:sumbeam/shared/open_page.dart';
import 'package:sumbeam/shared/detail_page.dart';
import 'package:sumbeam/shared/small_parts.dart';
import 'package:sumbeam/sync/sync_row.dart';
import 'package:sumbeam/shared/big_button.dart';
import 'package:sumbeam/shared/bottom_bar.dart';
import 'package:sumbeam/shared/tap_area.dart';

import 'support.dart';

/// The screens people hold, upright.
const _screens = {
  'iPhone SE, the first': Size(320, 568),
  'iPhone SE': Size(375, 667),
  'iPhone 13 mini': Size(375, 812),
  'iPhone 14': Size(390, 844),
  'iPhone 15 and 16': Size(393, 852),
  'iPhone 17': Size(402, 874),
  'iPhone 11': Size(414, 896),
  'iPhone Air': Size(420, 912),
  'iPhone 14 Plus': Size(428, 926),
  'iPhone 16 Plus': Size(430, 932),
  'iPhone 17 Pro Max': Size(440, 956),
  'a small Android phone': Size(360, 640),
  'Galaxy S': Size(360, 780),
  'Pixel': Size(412, 915),
  'a folding phone, closed': Size(344, 882),
  'a folding phone, open': Size(673, 841),
  'iPad mini': Size(744, 1133),
  'iPad': Size(820, 1180),
  'iPad Pro 13': Size(1024, 1366),
};

/// The Mac app's smallest window (macos/Runner/MainFlutterWindow.swift) and a large one.
const _macWindows = {'the smallest Mac window': Size(400, 600), 'a large Mac window': Size(1440, 900)};

const _found = Account(
  name: 'Bank A',
  key: 'a',
  kind: AccountKind.bank,
  amount: 50000,
  updatedBy: UpdatedBy.email,
  endings: ['1111'],
  found: Found(emails: 2, messages: ['m2', 'm1']),
);

/// What the browser's own bars take away, at the top and the bottom together.
const _bars = 160.0;

/// Nothing sticks out at the sides, and what is tapped to go on is above the keyboard. On a low screen it may take
/// some scrolling to get there.
Future<void> _fits(WidgetTester tester, String page) async {
  final size = tester.view.physicalSize / tester.view.devicePixelRatio;
  final end = size.height - tester.view.viewInsets.bottom / tester.view.devicePixelRatio;
  for (final element in find.byType(BigButton).evaluate().toList()) {
    final isInList = element.findAncestorWidgetOfExactType<ListView>() != null;
    if (end < 460 || isInList) {
      await Scrollable.ensureVisible(element, alignment: 0.5);
      await tester.pumpAndSettle();
    }
    final box = element.renderObject! as RenderBox;
    final place = box.localToGlobal(Offset.zero) & box.size;
    expect(place.left, greaterThanOrEqualTo(0), reason: page);
    expect(place.right, lessThanOrEqualTo(size.width), reason: page);
    expect(place.top, greaterThanOrEqualTo(0), reason: page);
    expect(place.bottom, lessThanOrEqualTo(end), reason: page);
  }
}

Future<void> _tapAndLook(WidgetTester tester, Pattern name) async {
  // A list builds what is further down only once it is near.
  if (button(name).evaluate().isEmpty) {
    final list = find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(button(name), 80, scrollable: list);
  }
  await tap(tester, name);
  await _fits(tester, 'after $name');
}

/// Types with the keyboard open, as on a phone, and closes it again.
Future<void> _typeWithKeyboard(WidgetTester tester, String text) async {
  final size = tester.view.physicalSize;
  tester.view.viewInsets = FakeViewPadding(bottom: size.height * (size.height > size.width ? 0.4 : 0.52));
  await tester.enterText(find.byType(EditableText).first, text);
  await tester.pumpAndSettle();
  await _fits(tester, 'while typing $text');
}

Future<void> _closeKeyboard(WidgetTester tester) async {
  tester.view.viewInsets = FakeViewPadding.zero;
  await tester.pumpAndSettle();
}

Future<void> _wholeSetup(WidgetTester tester, Size size, DeviceKind device) async {
  // The Android app can't connect Gmail yet, so its setup goes to the accounts instead.
  final hasGmail = device != DeviceKind.android;
  if (!hasGmail) androidApp();
  await openSetup(tester, size: size, device: device);
  if (device == DeviceKind.iphoneBrowser) tester.view.padding = FakeViewPadding.zero;
  await tester.pumpAndSettle();
  await _fits(tester, 'Welcome');
  if (device == DeviceKind.iphoneBrowser) {
    await _tapAndLook(tester, 'Add it to your Home Screen first');
    await _tapAndLook(tester, 'Carry on in this browser');
  }
  await _tapAndLook(tester, 'Continue with email');
  await _typeWithKeyboard(tester, 'new@example.com');
  await _tapAndLook(tester, 'Send the code');
  await _typeWithKeyboard(tester, '123456');
  await tap(tester, 'Continue');
  await _closeKeyboard(tester);
  await _fits(tester, 'You’re new here');
  await _tapAndLook(tester, 'Set up Sumbeam');
  final next = hasGmail ? 'Connect Gmail' : 'Continue';
  await _fits(tester, next);
  await _tapAndLook(tester, next);
  expect(button(RegExp('^Finish setting up')), findsWidgets, reason: 'Home has to be there');
}

Future<void> _everyTab(WidgetTester tester) async {
  await _tapAndLook(tester, RegExp('^Finish setting up'));
  await _tapAndLook(tester, RegExp('^Check'));
  await _typeWithKeyboard(tester, '1500');
  await _closeKeyboard(tester);
  await _tapAndLook(tester, 'Save 1 amount');
  if (find.byType(BottomBar).evaluate().isEmpty) return;
  await _tapAndLook(tester, 'Home');
}

void main() {
  setUpAll(loadFonts);
  WidgetController.hitTestWarningShouldBeFatal = true;

  for (final MapEntry(key: name, value: window) in _macWindows.entries) {
    testWidgets(name, (tester) async {
      await _wholeSetup(tester, window, DeviceKind.computer);
      await _everyTab(tester);
    });
  }

  testWidgets('a large Mac window with the menu made narrow, every tab', (tester) async {
    await openApp(tester, size: _macWindows['a large Mac window']!, device: DeviceKind.computer);
    await tap(tester, 'Collapse the menu');
    for (final tab in ['Activity', 'Accounts', 'Months', RegExp('^Inbox'), RegExp('^Settings'), 'Home']) {
      final place = find.byWidgetPredicate((w) => w is TapArea && w.label.startsWith(tab));
      await tester.tap(place.hitTestable().first);
      await tester.pumpAndSettle();
      await _fits(tester, '$tab');
    }
  });

  testWidgets('the Inbox keys window fits on a computer, with large text too', (tester) async {
    for (final (size, text) in const [(Size(1440, 900), 1.0), (Size(1440, 900), 2.0), (Size(1024, 640), 2.0)]) {
      await openApp(tester, size: size, textScale: text, device: DeviceKind.computer);
      final inbox = find.byWidgetPredicate((w) => w is TapArea && w.label.startsWith('Inbox'));
      await tester.tap(inbox.hitTestable().first);
      await tester.pumpAndSettle();
      await tap(tester, 'Keys');
      for (final row in ['Give that answer', 'Close this']) {
        final place = tester.getRect(words(row));
        expect(place.top, greaterThanOrEqualTo(0), reason: '$row, $size, text $text');
        expect(place.bottom, lessThanOrEqualTo(size.height), reason: '$row, $size, text $text');
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  for (final MapEntry(key: name, value: screen) in _screens.entries) {
    for (final isSideways in [false, true]) {
      final whole = isSideways ? screen.flipped : screen;
      testWidgets('$name${isSideways ? ', sideways' : ''}', (tester) async {
        await _wholeSetup(tester, whole, DeviceKind.iphoneIcon);
        await _everyTab(tester);
        await tester.pumpWidget(const SizedBox());

        final inBrowser = Size(whole.width, whole.height - (isSideways ? _bars / 2 : _bars));
        await _wholeSetup(tester, inBrowser, DeviceKind.iphoneBrowser);
        await _everyTab(tester);
        await tester.pumpWidget(const SizedBox());

        await _wholeSetup(tester, whole, DeviceKind.android);
        await _everyTab(tester);
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, every tab and a new entry', (tester) async {
        for (final size in [whole, Size(whole.width, whole.height - (isSideways ? _bars / 2 : _bars))]) {
          await openApp(tester, size: size);
          if (size != whole) tester.view.padding = FakeViewPadding.zero;
          await tester.pumpAndSettle();
          for (final tab in ['Activity', 'Accounts', 'Home']) {
            final place = find.byWidgetPredicate((w) => w is TapArea && w.label.startsWith(tab));
            await tester.tap(place.hitTestable().last);
            await tester.pumpAndSettle();
            await _fits(tester, tab);
          }
          await _tapAndLook(tester, RegExp('^Settings'));
          await backToTabs(tester);
          await _tapAndLook(tester, RegExp('^Inbox'));
          await _tapAndLook(tester, RegExp('^Where did it go'));
          await _tapAndLook(tester, 'Before and after');
          await tester.pumpWidget(const SizedBox());
          await openApp(tester, size: size);
          if (size != whole) tester.view.padding = FakeViewPadding.zero;
          await tester.pumpAndSettle();
          await _tapAndLook(tester, 'Add an entry');
          for (final digit in ['4', '5', '0']) {
            await tester.ensureVisible(button(digit));
            await tester.pumpAndSettle();
            await tester.tap(button(digit));
            await tester.pumpAndSettle();
          }
          await _fits(tester, 'a new entry');
          await tester.pumpWidget(const SizedBox());
        }
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, editing an account and why it is here', (tester) async {
        await openApp(
          tester,
          size: whole,
          data: december.copyWith(accounts: const [_found]),
        );
        await tester.tap(button('Accounts').hitTestable().last);
        await tester.pumpAndSettle();
        await _tapAndLook(tester, RegExp('^Bank A,'));
        await _tapAndLook(tester, RegExp('^Edit this account'));
        await _tapAndLook(tester, RegExp('^Found in 2 emails'));
        await _tapAndLook(tester, 'See another email');
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, picking categories', (tester) async {
        await openApp(tester, size: whole, data: withShopsToPick);
        await _tapAndLook(tester, RegExp('^Finish setting up'));
        await _tapAndLook(tester, RegExp('^Pick categories'));
        await _tapAndLook(tester, RegExp('^Sample Shop A'));
        expect(
          find.text('Home groceries', skipOffstage: false),
          findsOneWidget,
          reason: 'the picker says what goes in each category',
        );
        await tester.pumpWidget(const SizedBox());
        await openApp(tester, size: whole);
        await tap(tester, RegExp(r'^Settings( and your account)?($|, )'));
        await _tapAndLook(tester, RegExp('^Your money'));
        await _tapAndLook(tester, RegExp('^Categories'));
        await tester.pumpWidget(const SizedBox());
        await openApp(tester, size: whole);
        await tester.tap(button('Activity').hitTestable().last);
        await tester.pumpAndSettle();
        await _tapAndLook(tester, 'Select');
        await _fits(tester, 'several picked');
        await tester.tap(find.byWidgetPredicate((w) => w is TapArea && w.label.startsWith('Inbox')).hitTestable().last);
        await tester.pumpAndSettle();
        await _tapAndLook(tester, 'Choose');
        // On a short screen the bar covers it, as in Activity, so it is pressed without a finger.
        tester.widget<TapArea>(find.byWidgetPredicate((w) => w is TapArea && w.label.startsWith('Choose all'))).onTap();
        await tester.pumpAndSettle();
        await _fits(tester, 'several chosen');
        await tester.pumpWidget(const SizedBox());
        await openApp(tester, size: whole, data: withTrip);
        await tester.tap(button('Activity').hitTestable().last);
        await tester.pumpAndSettle();
        await _tapAndLook(tester, 'Label payments');
        await tester.pumpWidget(const SizedBox());
        await openApp(tester, size: whole, data: withFees);
        await tester.tap(button('Activity').hitTestable().last);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(EditableText).first, 'sample app');
        await tester.pumpAndSettle();
        await _tapAndLook(tester, RegExp('^Sample applications'));
        await tester.pumpWidget(const SizedBox());
        await openApp(tester, size: whole, data: withTrip);
        await tester.tap(find.byWidgetPredicate((w) => w is TapArea && w.label.startsWith('Inbox')).hitTestable().last);
        await tester.pumpAndSettle();
        if (words('Were you on a trip?').evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            words('Were you on a trip?'),
            200,
            scrollable: find.ancestor(of: find.byType(TodoCard).first, matching: find.byType(Scrollable)).first,
          );
        }
        expect(words('Were you on a trip?'), findsOneWidget);
        await _fits(tester, 'the trip question');
        await tester.pumpWidget(const SizedBox());
        await openApp(tester, size: whole, data: withQuiet);
        await tester.tap(find.byWidgetPredicate((w) => w is TapArea && w.label.startsWith('Inbox')).hitTestable().last);
        await tester.pumpAndSettle();
        expect(words('No messages from Sample Bank for 9 days'), findsOneWidget);
        await _fits(tester, 'the quiet bank question');
        // A wide window has its page open beside the list already.
        if (button(RegExp('^Last message')).evaluate().isEmpty) {
          await _tapAndLook(tester, RegExp('^No messages from Sample Bank'));
        }
        await _fits(tester, 'the quiet bank page');
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, lent and borrowed', (tester) async {
        await openApp(tester, size: whole, data: withLoan);
        await tester.tap(button('Activity').hitTestable().last);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(EditableText).first, 'Sample Friend');
        await tester.pumpAndSettle();
        await tap(tester, RegExp('^Sample Friend, Lent'));
        await _fits(tester, 'a lent entry');
        await tester.pumpWidget(const SizedBox());
        await openApp(tester, size: whole, data: withLoan);
        await tester.tap(find.byWidgetPredicate((w) => w is TapArea && w.label.startsWith('Inbox')).hitTestable().last);
        await tester.pumpAndSettle();
        // Only in the loan's card: the payback card from an invented friend has a "Yes, paid back" too.
        final loanCard = find.ancestor(of: find.textContaining('Sample Friend'), matching: find.byType(TodoCard));
        Finder found(String start) => find.descendant(
          of: loanCard,
          matching: find.byWidgetPredicate((w) => w is TapArea && w.label.startsWith(start)),
        );
        Finder area(String start) => found(start).last;
        Future<void> press(String start) async {
          final list = find.ancestor(of: find.byType(TodoCard).first, matching: find.byType(Scrollable)).first;
          for (var i = 0; i < 30 && found(start).evaluate().isEmpty; i++) {
            await tester.drag(list, const Offset(0, -150), warnIfMissed: false);
            await tester.pumpAndSettle();
          }
          await Scrollable.ensureVisible(tester.element(area(start)), alignment: 0.5);
          await tester.pumpAndSettle();
          await tester.tap(area(start));
          await tester.pumpAndSettle();
        }

        await press('Yes, paid back');
        await _fits(tester, 'a friend paid back');
        await tester.pumpWidget(const SizedBox());
        await openApp(tester, size: whole, data: withLoan);
        await tester.tap(find.byWidgetPredicate((w) => w is TapArea && w.label.startsWith('Inbox')).hitTestable().last);
        await tester.pumpAndSettle();
        await press('Sample Friend paying back');
        await _fits(tester, 'whether a friend paid back');
        await tester.pumpWidget(const SizedBox());
        await openApp(tester, size: whole, data: withLoan);
        await tester.tap(button('Activity').hitTestable().last);
        await tester.pumpAndSettle();
        final lookBack = button('Look back at other months').hitTestable();
        await tester.tap(lookBack.evaluate().isEmpty ? button('Months').hitTestable().last : lookBack.last);
        await tester.pumpAndSettle();
        final owed = button(RegExp('^Owed to you'));
        final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last;
        for (var i = 0; i < 30 && owed.evaluate().isEmpty; i++) {
          await tester.drag(page, const Offset(0, -150), warnIfMissed: false);
          await tester.pumpAndSettle();
        }
        expect(owed, findsOneWidget);
        await _fits(tester, 'what is owed');
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, work costs', (tester) async {
        await openApp(tester, size: whole, data: withWorkCost);
        await tester.tap(button('Activity').hitTestable().last);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(EditableText).first, 'Sample Hotel');
        await tester.pumpAndSettle();
        await tap(tester, RegExp('^Sample Hotel, Work'));
        await _fits(tester, 'a work cost');
        await tester.pumpWidget(const SizedBox());
        await openApp(tester, size: whole, data: withWorkCost);
        await tester.tap(find.byWidgetPredicate((w) => w is TapArea && w.label.startsWith('Inbox')).hitTestable().last);
        await tester.pumpAndSettle();
        final office = button(RegExp('^Office paying back'));
        final list = find.ancestor(of: find.byType(TodoCard).first, matching: find.byType(Scrollable)).first;
        for (var i = 0; i < 30 && office.evaluate().isEmpty; i++) {
          await tester.drag(list, const Offset(0, -150), warnIfMissed: false);
          await tester.pumpAndSettle();
        }
        await Scrollable.ensureVisible(tester.element(office.last), alignment: 0.5);
        await tester.pumpAndSettle();
        await tester.tap(office.last);
        await tester.pumpAndSettle();
        await _fits(tester, 'whether the office paid back');
        await tester.pumpWidget(const SizedBox());
        await openApp(tester, size: whole, data: withWorkCost);
        await tester.tap(button('Activity').hitTestable().last);
        await tester.pumpAndSettle();
        final lookBack = button('Look back at other months').hitTestable();
        await tester.tap(lookBack.evaluate().isEmpty ? button('Months').hitTestable().last : lookBack.last);
        await tester.pumpAndSettle();
        final owes = button(RegExp('^Office owes'));
        final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last;
        for (var i = 0; i < 30 && owes.evaluate().isEmpty; i++) {
          await tester.drag(page, const Offset(0, -150), warnIfMissed: false);
          await tester.pumpAndSettle();
        }
        expect(owes, findsOneWidget);
        await _fits(tester, 'what the office owes');
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, adding a credit card', (tester) async {
        await openApp(tester, size: whole);
        await tester.tap(button('Accounts').hitTestable().last);
        await tester.pumpAndSettle();
        await _tapAndLook(tester, RegExp('^Add an account'));
        await _tapAndLook(tester, 'Credit card');
        // On a wide screen the list beside has a BRAC account too. The window's row is on top.
        await tester.ensureVisible(button('BRAC Bank').last);
        await tester.pumpAndSettle();
        await tester.tap(button('BRAC Bank').last);
        await tester.pumpAndSettle();
        await _tapAndLook(tester, 'Next');
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, a card’s statements and its bill password', (tester) async {
        await openApp(tester, size: whole);
        await tester.tap(button('Accounts').hitTestable().last);
        await tester.pumpAndSettle();
        await _tapAndLook(tester, RegExp('^BRAC card,'));
        await _tapAndLook(tester, RegExp('^Bill password'));
        await tester.pumpWidget(const SizedBox());
        await openApp(tester, size: whole);
        await tester.tap(button('Accounts').hitTestable().last);
        await tester.pumpAndSettle();
        await _tapAndLook(tester, RegExp('^BRAC card,'));
        await _tapAndLook(tester, RegExp('^December'));
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, closing a card and the closed cards', (tester) async {
        await openApp(tester, size: whole, data: withClosedCard);
        await tester.tap(button('Accounts').hitTestable().last);
        await tester.pumpAndSettle();
        await _tapAndLook(tester, 'Closed cards');
        await tester.pumpWidget(const SizedBox());
        await openApp(tester, size: whole, data: withClosedCard);
        await tester.tap(button('Accounts').hitTestable().last);
        await tester.pumpAndSettle();
        await _tapAndLook(tester, RegExp('^BRAC card,'));
        await _tapAndLook(tester, 'Close this card');
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, a card’s limit', (tester) async {
        await openApp(tester, size: whole);
        await tester.tap(button('Accounts').hitTestable().last);
        await tester.pumpAndSettle();
        await _tapAndLook(tester, RegExp('^EBL card,'));
        await _tapAndLook(tester, RegExp('^Edit this account'));
        await _tapAndLook(tester, RegExp('^Card limit'));
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, a card’s picture and my photo', (tester) async {
        await openApp(tester, size: whole);
        await tester.tap(button('Accounts').hitTestable().last);
        await tester.pumpAndSettle();
        await _tapAndLook(tester, RegExp('^BRAC card,'));
        await _tapAndLook(tester, 'Card picture');
        await _tapAndLook(tester, 'Drawn card');
        final photo = (await tester.runAsync(() => inventedPhoto(const Size(800, 600))))!;
        openFullPage(tester.element(find.text('Drawn card')), MyPhotoPage('BRAC card', photo: photo));
        for (var i = 0; i < 3; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
          await tester.pump();
        }
        await tester.pumpAndSettle();
        await _fits(tester, 'on My photo');
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, a card’s limit that doesn’t add up', (tester) async {
        await openApp(tester, size: whole, data: withLimitGap);
        await tester.tap(button('Accounts').hitTestable().last);
        await tester.pumpAndSettle();
        await _tapAndLook(tester, RegExp('^BRAC card,'));
        await _tapAndLook(tester, RegExp('^Is a charge missing'));
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, whether two shop names are one shop', (tester) async {
        await openApp(tester, size: whole, data: withSameShop);
        await tester.tap(find.byWidgetPredicate((w) => w is TapArea && w.label.startsWith('Inbox')).hitTestable().last);
        await tester.pumpAndSettle();
        await _tapAndLook(tester, RegExp('^One shop'));
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, adding a provident fund', (tester) async {
        await openApp(tester, size: whole);
        await tester.tap(button('Accounts').hitTestable().last);
        await tester.pumpAndSettle();
        await _tapAndLook(tester, RegExp('^Add an investment'));
        await _tapAndLook(tester, 'PF');
        await _tapAndLook(tester, 'Next, the amount');
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, a way back in', (tester) async {
        await openApp(tester, size: whole);
        await openWayBack(tester);
        await _fits(tester, 'A way back in');
        await _tapAndLook(tester, RegExp('^Recovery key,'));
        await _tapAndLook(tester, 'Show the key');
        await _tapAndLook(tester, 'Back');
        await _tapAndLook(tester, RegExp('^Passcode,'));
        await _tapAndLook(tester, 'Choose a passcode');
        await _typeWithKeyboard(tester, 'river tea 42');
        await _closeKeyboard(tester);
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, starting without an account and adding one', (tester) async {
        await openSetup(tester, size: whole);
        await _fits(tester, 'Welcome');
        await _tapAndLook(tester, 'Start without an account');
        await tester.pumpWidget(const SizedBox());
        await openApp(
          tester,
          size: whole,
          server: MadeUpServer(speed: Duration.zero)..isGuest = true,
        );
        await _tapAndLook(tester, RegExp(r'^Settings( and your account)?($|, )'));
        await _tapAndLook(tester, RegExp('^Add an account to sync'));
        await _fits(tester, 'Add an account');
        await _tapAndLook(tester, 'Continue with email');
        await _typeWithKeyboard(tester, 'new@example.com');
        await _closeKeyboard(tester);
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, the lock with Face ID', (tester) async {
        await openApp(tester, size: whole, lock: await lockedWithFace());
        for (final link in ['Use Face ID', 'Forgot it? Sign out']) {
          await tester.ensureVisible(button(link));
          await tester.pumpAndSettle();
          expect(button(link).hitTestable(), findsOneWidget, reason: link);
        }
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, the code for deleting the account', (tester) async {
        await openApp(tester, size: whole);
        await openDeleteCode(tester);
        await _fits(tester, 'Enter the code');
        await _typeWithKeyboard(tester, '482913');
        await _closeKeyboard(tester);
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, SMS by email', (tester) async {
        await openApp(tester, size: whole);
        await openSmsSetup(tester, gmailWorks: false);
        await _fits(tester, 'Connect Gmail first');
        await tester.pumpWidget(const SizedBox());
        await openApp(tester, size: whole);
        await openSmsSetup(tester);
        await _fits(tester, 'Send bank SMS to your Gmail');
        await _tapAndLook(tester, 'Done, wait for one');
        expect(button('Continue'), findsOneWidget, reason: 'the SMS arrived');
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, splitting an entry', (tester) async {
        await openApp(tester, size: whole);
        await tap(tester, 'Activity');
        await tap(tester, RegExp('^Shwapno, Food, ৳1,860'));
        await scrollTo(tester, button(RegExp('^Split')));
        await _tapAndLook(tester, RegExp('^Split'));
        await _fits(tester, 'How much is for something else?');
        // A computer's own number keys, because a sideways phone may hide some of the large keys.
        for (final key in [LogicalKeyboardKey.digit5, LogicalKeyboardKey.digit0, LogicalKeyboardKey.digit0]) {
          await tester.sendKeyEvent(key);
        }
        await tester.pumpAndSettle();
        await _tapAndLook(tester, 'Next');
        await _tapAndLook(tester, RegExp('^Household'));
        await _fits(tester, 'Split ৳1,860');
        // On a short sideways phone the notice covers the part's row until it goes.
        await tester.pump(const Duration(seconds: 30));
        await tester.pumpAndSettle();
        await _tapAndLook(tester, RegExp(r'^Household.*৳500'));
        await _fits(tester, 'Household, ৳500');
        await _tapAndLook(tester, RegExp('^Goes with'));
        await _fits(tester, 'Which entry does it go with?');
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, reminders', (tester) async {
        await openApp(tester, size: whole, reminders: FakePhone());
        await _fits(tester, 'Allow reminders?');
        await _tapAndLook(tester, 'Not now');
        openPage(tester.element(find.byType(Navigator).last), const NoticesPage());
        await tester.pumpAndSettle();
        await _fits(tester, 'Reminders');
        await _tapAndLook(tester, RegExp('^At'));
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, adding a device', (tester) async {
        await openApp(tester, size: whole);
        await openAddDevice(tester);
        await _fits(tester, 'Add a device');
        expect(find.textContaining('open “Add a device” and scan', findRichText: true), findsOneWidget);
        final request = readAddLink(Uri.parse((await NewDevice.start()).link(Uri.base, 'phone')).fragment)!;
        final here = tester.element(find.byType(Navigator).last);
        markAddingDevice(LockScope.of(here).kept);
        askToAddDevice(here, request);
        await tester.pumpAndSettle();
        await _fits(tester, 'Does it show ${request.code}?');
        await _tapAndLook(tester, 'Not now');
        expect(find.text('Nothing was sent'), findsWidgets);
        await openNewDevice(tester);
        await _fits(tester, 'Add this device');
        await _tapAndLook(tester, 'No other device? Use your recovery key');
        await _typeWithKeyboard(tester, MadeUpServer.paperKey);
        await _closeKeyboard(tester);
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, unlocking after a restart and moving the money here', (
        tester,
      ) async {
        await openApp(tester, size: whole);
        await openUnlockOnce(tester);
        await _fits(tester, 'Unlock your iPhone once');
        openFullPage(tester.element(find.byType(Navigator).first), const ListCard(children: [MoveHereRow()]));
        await tester.pumpAndSettle();
        await _fits(tester, 'Move your money here');
        final step = ValueNotifier(moveSteps.first);
        await openMoveHere(tester, step);
        for (final shown in moveSteps) {
          step.value = shown;
          await tester.pumpAndSettle();
          await _fits(tester, 'Moving your money here, ${shown.runtimeType}');
        }
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, turning sync off', (tester) async {
        final server = MadeUpServer(speed: Duration.zero);
        await server.syncAcrossDevices(on: true);
        await openApp(tester, size: whole, server: server);
        openPage(tester.element(find.byType(Navigator).last), const DetailPage(title: 'Test', children: [SyncRow()]));
        await tester.pumpAndSettle();
        await _tapAndLook(tester, RegExp('^Sync across devices'));
        await _tapAndLook(tester, RegExp('^Stop on all devices'));
        await _tapAndLook(tester, 'Delete it');
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, saving and opening a backup file', (tester) async {
        await useBackupFile(tester);
        await openApp(tester, size: whole);
        await openBackupPage(tester);
        await _fits(tester, 'Backup file');
        await openSaveBackupPage(tester);
        await _fits(tester, 'Choose a password');
        await _typeWithKeyboard(tester, backupPassword);
        await _closeKeyboard(tester);
        await tester.pumpWidget(const SizedBox());
        await openSetup(tester, size: whole);
        await _tapAndLook(tester, 'Open a backup file');
        await _typeWithKeyboard(tester, 'wrong');
        await _closeKeyboard(tester);
        await typeBackupPassword(tester, backupPassword);
        await _fits(tester, 'Backup of 25 December');
        await _tapAndLook(tester, 'Bring it back');
        expect(find.text('Everything is back'), findsOneWidget);
      });

      testWidgets('$name${isSideways ? ', sideways' : ''}, scanning a new device’s QR code', (tester) async {
        await openApp(tester, size: whole);
        final camera = FakeCamera();
        await openScanPage(tester, camera);
        for (final problem in scanStates) {
          camera.problem(problem);
          await tester.pumpAndSettle();
          await _fits(tester, 'Scan the QR code, $problem');
        }
      });
    }
  }
}
