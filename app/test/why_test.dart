import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/loading/read_why.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/why/reasons.dart';
import 'package:sumbeam/why/why_message.dart';

import 'support.dart';

const _card = Account(
  name: 'Bracbank card',
  key: 'a',
  kind: AccountKind.card,
  amount: 1864000,
  updatedBy: UpdatedBy.email,
  endings: ['1111'],
  found: Found(emails: 14, messages: ['m2', 'm1']),
);

/// A phone and a large window, with normal and large text.
const _windows = [(Size(390, 844), 1.0), (Size(320, 568), 2.0), (Size(1280, 800), 1.0)];

final _money = december.copyWith(
  accounts: [_card],
  entries: [
    Entry(
      id: 'e',
      kind: EntryKind.spent,
      day: december.today,
      name: 'Sample Store',
      category: 'Shopping',
      amount: 125000,
      account: 'Bracbank card',
      source: EntrySource.email,
      messages: const ['m1'],
    ),
  ],
);

WhyMessage _message({String sender = 'alerts@bracbank.example', String? text = 'card ***1111', String? deletedAt}) =>
    readWhy({
      'channel': 'email',
      'sender': sender,
      'receivedAt': '2026-12-24T08:14:00.000Z',
      'text': text,
      'deletedAt': deletedAt,
      'pieces': [
        {
          'what': 'card',
          'words': 'card',
          if (text != null) ...{'start': 0, 'end': 4},
        },
        {
          'what': 'account',
          'words': '***1111',
          if (text != null) ...{'start': 5, 'end': 12},
        },
        {'what': 'something new', 'words': 'x'},
      ],
    });

void main() {
  setUpAll(loadFonts);

  test('an answer without a text keeps its words, and an unknown kind of piece is left out', () {
    final gone = _message(text: null, deletedAt: '2027-03-24T08:14:00.000Z');
    expect((gone.text, gone.deletedOn!.day, gone.receivedAt.hour), (null, 24, 14));
    expect(gone.pieces.map((p) => (p.words, p.start)), [('card', null), ('***1111', null)]);
  });

  test('only an email whose text is gone opens in Gmail', () {
    WhyMessage message({bool isSms = false, String? text}) => WhyMessage(
      isSms: isSms,
      sender: 'alerts@bank.example',
      receivedAt: DateTime.utc(2026, 8, 3),
      text: text,
      gmailLink: 'https://mail.google.com/mail/?authuser=you%40example.com#search/rfc822msgid:x',
    );
    expect(message().openInGmail, startsWith('https://mail.google.com/'));
    expect(message(isSms: true).openInGmail, isNull);
    expect(message(text: 'card ***1111').openInGmail, isNull);
    expect(_message(text: null).openInGmail, isNull, reason: 'no link came');
  });

  testWidgets('the old email has the Open in Gmail row in place of the clock row, and the newer one has none', (
    tester,
  ) async {
    await openApp(tester, data: _money);
    await tester.tap(button('Accounts'));
    await tester.pumpAndSettle();
    await tap(tester, RegExp('^Bracbank card, Ending 1111, in 14 emails'));
    await scrollTo(tester, button(RegExp('^Edit this account')));
    await tap(tester, RegExp('^Edit this account'));
    await tap(tester, RegExp('^Found in 14 emails, Ending 1111. See'));
    expect(button('Open in Gmail, Sumbeam never kept its text: it was over 90 days old'), findsOneWidget);
    expect(find.text('The email’s text was never saved'), findsNothing);
    await scrollTo(tester, button('See another email'));
    await tap(tester, 'See another email');
    expect(button(RegExp('^Open in Gmail')), findsNothing);
  });

  test('an account says where its name, kind and number come from', () {
    final reasons = whyAccount(_message(), _card, _card);
    expect(reasons.fromSender!.words, 'bracbank');
    expect(reasons.inText.map((r) => r.piece.words), ['card', '***1111']);
    expect(whyAccount(_message(), _card.ofKind(AccountKind.bank), _card).inText.first.why, contains('You chose Bank'));
    // A renamed account still shows where its first name came from.
    final renamed = _card.copyWith(name: 'Mine', firstName: 'Bracbank card');
    expect(whyAccount(_message(), renamed, renamed).fromSender!.why, 'Where the name Bracbank card comes from');
    expect(whyAccount(_message(sender: ''), _card, _card).fromSender, isNull);
    const other = Account(name: 'Typed', kind: AccountKind.bank, amount: null, endings: ['2222']);
    final typed = whyAccount(_message(), other, other);
    expect((typed.fromSender, typed.inText.length), (null, 1), reason: 'the number is another account’s');
  });

  testWidgets('an account and an entry show the email behind them, in every window', (tester) async {
    for (final (size, textScale) in _windows) {
      await openApp(tester, data: _money, size: size, textScale: textScale);
      await tester.tap(button('Accounts'));
      await tester.pumpAndSettle();
      await tap(tester, RegExp('^Bracbank card, Ending 1111, in 14 emails'));
      await scrollTo(tester, button(RegExp('^Edit this account')));
      await tap(tester, RegExp('^Edit this account'));
      await tap(tester, RegExp('^Found in 14 emails, Ending 1111. See'));
      expect(find.text('Why it’s here'), findsOneWidget);
      expect(words('One of 14 emails about the number ending 1111.'), findsOneWidget);
      await scrollTo(tester, button('See another email'));
      await tap(tester, 'See another email');
      await tester.pumpWidget(const SizedBox());

      await openApp(tester, data: _money, size: size, textScale: textScale);
      await tester.tap(button('Activity'));
      await tester.pumpAndSettle();
      // A wide window shows it in the list and beside it.
      final row = button(RegExp('^Sample Store')).first;
      await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      await scrollTo(tester, button(RegExp('^Email about')));
      await tap(tester, RegExp('^Email about'));
      expect(find.text('Why this entry'), findsOneWidget);
      await scrollTo(tester, find.text('Why it was read as spending'));
      await scrollTo(tester, find.text('Why it’s on Bracbank card'));
      await tester.pumpWidget(const SizedBox());
    }
  });
}
