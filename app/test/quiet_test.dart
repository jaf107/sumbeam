import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/inbox/todo_card.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/money/quiet.dart';
import 'package:sumbeam/money/taka.dart';

import 'support.dart';

final _today = day(2026, 12, 25);

/// A bank that wrote on each of [days], by email.
MyMoney _writes(List<DateTime> days) => december.copyWith(
  accounts: [
    ...december.accounts,
    const Account(name: 'Sample Bank', kind: AccountKind.bank, amount: null),
  ],
  entries: [
    for (final (i, d) in days.indexed)
      Entry(
        id: 'e$i',
        kind: EntryKind.spent,
        day: d,
        name: 'SAMPLE SHOP',
        category: 'Food',
        amount: taka(100),
        account: 'Sample Bank',
        source: EntrySource.email,
      ),
  ],
);

/// Only Sample Bank. Later on, the made-up December's own banks go quiet too.
List<String> _quiet(MyMoney money, [DateTime? today]) => [
  for (final q in money.quietSources(today ?? _today))
    if (q.account.name == 'Sample Bank') q.account.name,
];

void main() {
  setUpAll(loadFonts);
  WidgetController.hitTestWarningShouldBeFatal = true;

  test('a busy bank that goes quiet is asked about, once', () {
    final quiet = withQuiet.quietSources(_today).single;
    expect(quiet.title, 'No messages from Sample Bank for 9 days');
    expect(quiet.usually, 'It usually sends one every 2 days.');
    expect(quiet.last, day(2026, 12, 16));
    expect(quiet.way, 'Email');
    expect(_quiet(withQuiet, day(2026, 12, 21)), isEmpty, reason: '5 days is not yet quiet');
    expect(december.quietSources(_today), isEmpty, reason: 'the made-up December has no quiet bank');
  });

  test('a bank that rarely writes is not asked about', () {
    final rare = _writes([for (var i = 0; i < 8; i++) day(2026, 6, 14).plusDays(i * 20)]); // last on 1 Nov
    expect(_quiet(rare), isEmpty, reason: '54 days is less than 3 times 20');
    expect(_quiet(rare, day(2027, 1, 5)), ['Sample Bank'], reason: '65 days is more than 3 times 20');
    final few = _writes([for (var i = 0; i < 5; i++) day(2026, 11, 1).plusDays(i)]);
    expect(_quiet(few), isEmpty, reason: 'too few messages to know its rhythm');
  });

  test('"I didn\'t use it" waits for a new quiet spell, and "Stop asking" stops', () {
    final quiet = withQuiet.quietSources(_today).single;
    final unused = withQuiet.withQuietAnswered(quiet, forGood: false);
    expect(_quiet(unused), isEmpty);
    expect(_quiet(unused, day(2027, 1, 20)), isEmpty, reason: 'the same quiet spell');
    final wroteAgain = unused.copyWith(
      entries: [
        ...unused.entries,
        ...(_writes([day(2026, 12, 26)]).entries),
      ],
    );
    expect(_quiet(wroteAgain, day(2027, 1, 5)), ['Sample Bank'], reason: 'a new message, then quiet again');

    final stopped = withQuiet.withQuietAnswered(quiet, forGood: true);
    expect(_quiet(stopped.copyWith(entries: wroteAgain.entries), day(2027, 1, 5)), isEmpty);
  });

  test('a removed account is never asked about', () {
    expect(_quiet(withQuiet.withoutAccount('Sample Bank')), isEmpty);
  });

  testWidgets('the Inbox asks, and "Stop asking" is remembered', (tester) async {
    await openApp(tester, data: withQuiet);
    await tap(tester, RegExp('^Inbox'));
    const title = 'No messages from Sample Bank for 9 days';
    final card = find.ancestor(of: words(title), matching: find.byType(TodoCard));
    expect(card, findsOneWidget);
    await tester.tap(find.descendant(of: card, matching: button('Stop asking')));
    await tester.pumpAndSettle();
    expect(find.text('Sumbeam won’t ask about Sample Bank again'), findsOneWidget);
    expect(words(title), findsNothing);
  });

  testWidgets('its page shows when the bank last wrote, and opens the setup', (tester) async {
    await openApp(tester, data: withQuiet);
    await tap(tester, RegExp('^Inbox'));
    await tap(tester, RegExp('^No messages from Sample Bank'));
    expect(button(RegExp('^Last message, 16 Dec')), findsOneWidget);
    expect(button(RegExp('^Where it comes from, Email')), findsOneWidget);
    await tap(tester, 'Check my email setup');
    expect(words('Gmail is working'), findsWidgets);
  });
}
