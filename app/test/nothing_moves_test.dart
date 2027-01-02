import 'package:flutter/services.dart';

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sumbeam/entries/link_page.dart';
import 'package:sumbeam/home/category_tiles.dart';
import 'package:sumbeam/home/day_bars.dart';
import 'package:sumbeam/home/home_cards.dart';
import 'package:sumbeam/inbox/answer_tiles.dart';
import 'package:sumbeam/inbox/todo_card.dart';
import 'package:sumbeam/kept/move_step.dart';
import 'package:sumbeam/loading/read_money.dart';
import 'package:sumbeam/loading/rows.dart' show Tables;
import 'package:sumbeam/lock/face_unlock.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/lock/lock.dart';
import 'package:sumbeam/look/icons.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/made_up/made_up_server.dart';
import 'package:sumbeam/made_up/questions.dart';
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/money_store.dart';
import 'package:sumbeam/money/split.dart';
import 'package:sumbeam/money/taka.dart';
import 'package:sumbeam/months/kept_bars.dart';
import 'package:sumbeam/server/server.dart';
import 'package:sumbeam/setup/device_kind.dart';
import 'package:sumbeam/shared/big_button.dart';
import 'package:sumbeam/shared/detail_page.dart';
import 'package:sumbeam/shared/link_button.dart';
import 'package:sumbeam/shared/notice_bar.dart';
import 'package:sumbeam/shared/number_keys.dart';
import 'package:sumbeam/shared/open_page.dart';
import 'package:sumbeam/shared/progress_bar.dart';
import 'package:sumbeam/shared/same_height.dart';
import 'package:sumbeam/shared/search_field.dart';
import 'package:sumbeam/shared/segments.dart';
import 'package:sumbeam/shared/side_menu.dart';
import 'package:sumbeam/shared/small_parts.dart';
import 'package:sumbeam/shared/switch_row.dart';
import 'package:sumbeam/shared/taka_box.dart';
import 'package:sumbeam/shared/tap_area.dart';
import 'package:sumbeam/shared/text_box.dart';
import 'package:sumbeam/shared/tick_box.dart';
import 'package:sumbeam/sync/new_device_page.dart';
import 'package:sumbeam/sync/scan_page.dart';
import 'package:sumbeam/sync/sync_row.dart';

import 'support.dart';

/// Phones, one with larger text, a tablet, a computer and the smallest Mac window.
const _windows = [
  (Size(440, 956), 1.0),
  (Size(390, 844), 1.0),
  (Size(320, 568), 1.0),
  (Size(390, 844), 1.35),
  (Size(390, 844), 2.0),
  (Size(820, 1180), 1.0),
  (Size(1280, 800), 1.0),
  // The Mac app's smallest window.
  (Size(400, 600), 1.0),
];

final _segments = find.byWidgetPredicate((w) => w is Segments);

Finder _area(Pattern label) => find.byWidgetPredicate(
  (w) => w is TapArea && (label is RegExp ? label.matchAsPrefix(w.label) != null : w.label == label),
  skipOffstage: false,
);

/// Does what a tap does, without scrolling there first, since scrolling would hide what moved.
Future<void> _press(WidgetTester tester, Pattern label) async {
  // Not returned, or a tap that opens a sheet would only be done once the sheet is closed.
  tester.widget<TapArea>(_area(label).first).onTap();
}

/// Scrolls the page until it is there, since a long page only builds what is near.
Future<void> _bring(WidgetTester tester, Finder finder) async {
  final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;
  for (var i = 0; i < 40 && finder.evaluate().isEmpty; i++) {
    await tester.drag(page, const Offset(0, -150), warnIfMissed: false);
    await tester.pump();
  }
  await Scrollable.ensureVisible(tester.element(finder.first), alignment: 0.4);
  await tester.pumpAndSettle();
}

/// Does something, and fails when one of [finders] is then in another place.
Future<void> _staysPut(
  WidgetTester tester,
  String what,
  Future<void> Function() act,
  Map<String, Finder> finders,
) async {
  Map<String, Offset> places() => {
    for (final MapEntry(:key, :value) in finders.entries) key: tester.getTopLeft(value.first),
  };
  final before = places();
  await act();
  await tester.pumpAndSettle();
  final after = places();
  for (final name in finders.keys) {
    expect((after[name]! - before[name]!).distance, lessThan(0.01), reason: '$name moved after $what');
  }
}

void _onEveryWindow(String description, Future<void> Function(WidgetTester tester, Size size, double text) body) {
  for (final (size, text) in _windows) {
    testWidgets('$description, ${size.width.round()} wide, text $text times as large', (t) => body(t, size, text));
  }
}

/// Four months that differ in everything: how much, how many categories, and what they are compared with.
final _months = december.copyWith(
  entries: [
    for (final (month, income, spent, count) in const [
      (9, 90000, 80000, 1),
      (10, 239179, 1112179, 2),
      (11, 206337, 151337, 9),
      (12, 220000, 98765, 4),
    ]) ...[
      Entry(
        id: 'income $month',
        kind: EntryKind.income,
        day: day(2026, month, 1),
        name: 'Salary',
        category: 'Income',
        account: 'Cash',
        amount: taka(income),
      ),
      for (var i = 0; i < count; i++)
        Entry(
          id: 'spent $month $i',
          kind: EntryKind.spent,
          day: day(2026, month, 2 + i),
          name: 'Shop $i',
          category: 'Category $i',
          account: 'Cash',
          amount: taka(spent ~/ count + i),
        ),
    ],
  ],
);

Future<void> _openMonths(WidgetTester tester, Size size) async {
  if (size.width >= 600) return tap(tester, 'Months');
  await tap(tester, 'Activity');
  await tap(tester, 'Look back at other months');
}

/// Lets the test say when the SMS arrives.
class _SmsLater extends MadeUpServer {
  _SmsLater() : super(speed: Duration.zero);

  final sms = Completer<Account?>();

  @override
  Future<Account?> firstSms() => sms.future;
}

void main() {
  setUpAll(loadFonts);

  _onEveryWindow('waiting for an SMS moves nothing', (tester, size, text) async {
    final server = _SmsLater();
    await openApp(tester, size: size, textScale: text, server: server);
    await openSmsSetup(tester);
    final all = {
      'the title': find.text('Send bank SMS to your Gmail'),
      'the last step': find.text('Choose Run Immediately.'),
      'the second button': find.byWidgetPredicate((w) => w is BigButton && w.name == 'Paste SMS instead'),
      'the link': find.byType(LinkButton),
    };
    await _staysPut(tester, 'Done', () => _press(tester, 'Done, wait for one'), all);
    await _staysPut(tester, '3 minutes', () => tester.pump(const Duration(minutes: 3)), all);
    await _staysPut(tester, 'an SMS', () async => server.sms.complete(december.accountCalled('bKash')), all);
  });

  _onEveryWindow('picking the day a card was closed moves nothing', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await tap(tester, 'Accounts');
    await tap(tester, RegExp('^BRAC card,'));
    await scrollTo(tester, button('Close this card'));
    await tap(tester, 'Close this card');
    final all = {
      'the title': find.textContaining('Close BRAC card?', findRichText: true),
      'the button': find.byWidgetPredicate((w) => w is BigButton && w.name == 'Close it'),
    };
    await _staysPut(tester, 'another day', () async {
      await tap(tester, RegExp('^Closed on'));
      await tap(tester, '20 December');
    }, all);
    expect(find.text('20 December'), findsOneWidget);
  });

  _onEveryWindow('choosing how a card’s limit works moves nothing', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await tap(tester, 'Accounts');
    await tap(tester, RegExp('^EBL card,'));
    await scrollTo(tester, button(RegExp('^Edit this account')));
    await tap(tester, RegExp('^Edit this account'));
    await tap(tester, RegExp('^Card limit'));
    final all = {
      'the kinds': _segments,
      'the taka box': find.bySemanticsLabel('Taka limit'),
      'the button': find.byWidgetPredicate((w) => w is BigButton && w.name == 'Save'),
    };
    for (final kind in ['One limit', 'Taka and dollar', 'One limit']) {
      await _staysPut(tester, kind, () => _press(tester, kind), all);
    }
  });

  _onEveryWindow('choosing a card’s picture moves nothing', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await tap(tester, 'Accounts');
    await tap(tester, RegExp('^BRAC card,'));
    await tap(tester, 'Card picture');
    final all = {
      'the bank row': find.text('Bank’s picture'),
      'the drawn row': find.text('Drawn card'),
      'the colours': find.bySemanticsLabel('Blue card'),
      'the photo row': find.text('My photo'),
    };
    for (final (what, label) in [
      ('Drawn card', 'Drawn card'),
      ('a colour', 'Gold card'),
      ('Bank’s picture', 'Bank’s picture'),
    ]) {
      await _staysPut(tester, what, () => _press(tester, label), all);
    }
  });

  _onEveryWindow('picking a way back in moves nothing', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await openWayBack(tester);
    for (final way in ['Passcode', 'Recovery key', 'Passkey', 'Recovery key']) {
      await _staysPut(tester, way, () => _press(tester, RegExp('^$way,')), {
        'the title': find.text('A way back in'),
        'the warning': find.text('Nobody else can open it'),
        'the button': find.byType(BigButton),
      });
    }
  });

  _onEveryWindow('the code under the QR code moves nothing when it comes', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    openFullPage(tester.element(find.byType(Navigator).first), NewDevicePage(onBack: () {}, onAdded: () {}));
    // The first frame builds the page with dashes, and the code comes a moment after.
    await tester.pump();
    final dashes = find.text('–––\u00A0–––', findRichText: true, skipOffstage: false);
    expect(dashes, findsOneWidget);
    final link = find.byType(LinkButton, skipOffstage: false);
    final before = (tester.getRect(dashes), tester.getTopLeft(link));
    await tester.pumpAndSettle();
    final code = find.textContaining(RegExp(r'^\d{3}\u00A0\d{3}$'), findRichText: true);
    expect((tester.getRect(code), tester.getTopLeft(link)), before);
    expect(find.bySemanticsLabel(RegExp(r'^Code \d{3}\u00A0\d{3}$')), findsOneWidget);
  });

  _onEveryWindow('the scan moves nothing when the camera has a problem', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    final camera = FakeCamera();
    await openScanPage(tester, camera);
    final places = {'the title': find.text('Scan the QR code'), 'the box': find.byType(EmptyCamera)};
    await _staysPut(tester, 'a QR code of something else', () async => camera.seen('https://example.com/menu'), places);
    expect(find.text('Not a Sumbeam QR code'), findsOneWidget);
    for (final problem in scanStates) {
      await _staysPut(tester, 'the camera: $problem', () async => camera.problem(problem), places);
    }
  });

  _onEveryWindow('deleting with a code moves nothing', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await openDeleteCode(tester);
    await tester.enterText(find.byType(EditableText), '482');
    final places = {
      'the title': find.text('Enter the code'),
      'the box': find.byType(TextBox),
      'the button': find.byType(BigButton),
    };
    await _staysPut(tester, 'too few digits', () => _press(tester, 'Delete everything'), places);
    expect(find.text('Type all 6 digits.'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), '482913');
    await _staysPut(tester, 'Deleting everything…', () => _press(tester, 'Delete everything'), places);
  });

  _onEveryWindow('locking with a passcode moves nothing', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await openWayBack(tester);
    await tap(tester, RegExp('^Passcode,'));
    await tap(tester, 'Choose a passcode');
    for (final box in [0, 1]) {
      await tester.enterText(find.byType(EditableText).at(box), 'river 42 tea');
    }
    await _staysPut(tester, 'Locking with this passcode…', () => _press(tester, 'Lock with this passcode'), {
      'the title': find.text('Choose a passcode'),
      'the boxes': find.byType(TextBox),
      'the button': find.byType(BigButton),
    });
    expect(find.text('Locking with this passcode…'), findsOneWidget);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
  });

  _onEveryWindow('a backup file’s passwords move nothing', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await openSaveBackupPage(tester);
    final places = {
      'the title': find.text('Choose a password'),
      'the boxes': find.byType(TextBox),
      'the warning': find.text('Nobody can reset it'),
      'the button': find.byType(BigButton),
    };
    await _staysPut(tester, 'too short', () => _press(tester, 'Save the file'), places);
    expect(find.text('Use at least 8 letters or digits'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await useBackupFile(tester);
    await openSetup(tester, size: size, textScale: text);
    await tap(tester, 'Open a backup file');
    final opening = {
      'the title': find.text('Type its password'),
      'the box': find.byType(TextBox),
      'the button': find.byType(BigButton),
    };
    await tester.enterText(find.byType(EditableText), 'wrong');
    await _staysPut(tester, 'a wrong password', () => typeBackupPassword(tester, 'wrong'), opening);
    expect(find.text('That password doesn’t open this file'), findsOneWidget);
  });

  _onEveryWindow('sync that stays on moves nothing', (tester, size, text) async {
    final server = _NoInternet();
    await server.syncAcrossDevices(on: true);
    await openApp(tester, size: size, textScale: text, server: server);
    openPage(tester.element(find.byType(Navigator).last), const DetailPage(title: 'Test', children: [SyncRow()]));
    await tester.pumpAndSettle();
    await tap(tester, RegExp('^Sync across devices'));
    await tap(tester, RegExp('^Stop on all devices'));
    await _staysPut(tester, 'Delete it', () => _press(tester, 'Delete it'), {
      'the switch': find.byType(SwitchRow),
      'Add a device': find.byType(ListRow),
    });
  });

  _onEveryWindow('a wrong recovery key on a new device moves nothing', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await openNewDevice(tester);
    await tap(tester, 'No other device? Use your recovery key');
    await tester.enterText(find.byType(EditableText).first, 'AAAA BBBB');
    await _staysPut(tester, 'a wrong key', () => _press(tester, 'Open my data'), {
      'the title': find.text('Type your recovery key'),
      'the box': find.byType(TextBox),
      'the button': find.byType(BigButton),
    });
    expect(find.text('That key doesn’t open your data.'), findsOneWidget);
  });

  _onEveryWindow('choosing a month moves nothing', (tester, size, text) async {
    await openApp(tester, data: _months, size: size, textScale: text);
    await _openMonths(tester, size);
    for (final month in ['Nov', 'Oct', 'Sep', 'Dec', 'Sep', 'Nov']) {
      await _staysPut(tester, month, () => _press(tester, month), {
        'the row of months': _segments,
        'the chart': words('Day by day'),
      });
    }
    // The bars choose a month too, and the page may be scrolled then.
    await _bring(tester, find.byType(KeptBars));
    for (final month in ['December', 'September', 'October', 'November']) {
      await _staysPut(tester, month, () => _press(tester, RegExp('$month, (kept|overspent)')), {
        'the bars': find.byType(KeptBars),
        'the total': find.textContaining('Income minus spending'),
        'the card below': find.textContaining('in total', skipOffstage: false),
      });
    }
    expect(tester.takeException(), isNull);
  });

  _onEveryWindow('choosing what Home shows moves nothing', (tester, size, text) async {
    for (final data in [december, _months]) {
      await openApp(tester, data: data, size: size, textScale: text);
      final all = {
        for (final part in [DayBars, CategoryTiles, ComingUpCard]) '$part': find.byType(part, skipOffstage: false),
      };
      for (final view in ['Income', 'Both', 'Spent']) {
        await _staysPut(tester, view, () => _press(tester, view), all);
      }
      final bars = tester.widget<DayBars>(find.byType(DayBars, skipOffstage: false));
      for (final date in [1, 5, 12]) {
        await _staysPut(tester, 'day $date', () async => bars.onPick(day(2026, 12, date)), all);
      }
      await _staysPut(tester, 'Back', () => _press(tester, 'Show everything'), all);
      await _staysPut(tester, 'a tile', () => _press(tester, RegExp('.* percent')), all);
      await _staysPut(tester, 'Back', () => _press(tester, 'Show everything'), all);
      for (final period in ['7 days', '30 days', 'This month']) {
        if (size.width < 600) {
          await _press(tester, RegExp('.*change the period'));
          await tester.pumpAndSettle();
        }
        await _staysPut(tester, period, () => _press(tester, RegExp('(Last )?$period')), all);
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  _onEveryWindow('searching in Activity leaves the list where it is', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await tap(tester, 'Activity');
    final list = {'the first card': words('Today'), 'the kinds': _segments};
    await _staysPut(tester, 'a search', () => tester.enterText(find.byType(TextBox).first, 'food'), list);
    await _staysPut(tester, 'no search', () => tester.enterText(find.byType(TextBox).first, ''), list);
  });

  _onEveryWindow('answering in the Inbox leaves the next question where it is', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await tap(tester, RegExp('^Inbox'));
    for (final (answer, next) in [('Food', RegExp('^Paid twice')), ('Just one', RegExp('^Moved to yourself'))]) {
      await _bring(tester, _area(answer));
      final below = {'the next question': _area(next)};
      await _staysPut(tester, answer, () => _press(tester, answer), below);
      await _staysPut(tester, 'Undo', () => _press(tester, 'Undo'), below);
      await _press(tester, answer);
      await tester.pumpAndSettle();
    }
  });

  _onEveryWindow('picking a category for a shop moves nothing', (tester, size, text) async {
    await openApp(tester, data: withShopsToPick, size: size, textScale: text);
    await tap(tester, RegExp('^Finish setting up'));
    await tap(tester, RegExp('^Pick categories'));
    await _bring(tester, _area(RegExp('^Sample Shop A')));
    await tap(tester, RegExp('^Sample Shop A'));
    final list = {'the shop': _area(RegExp('^Sample Shop A')), 'the next shop': _area(RegExp('^Sample Shop B'))};
    await _staysPut(tester, 'a category', () => _press(tester, 'Household'), list);
  });

  _onEveryWindow('picking a category for a new entry moves nothing', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await tap(tester, 'Add an entry');
    final boxes = {'the category': _area(RegExp('^Category, ')), 'the account': _area(RegExp('^Account, '))};
    for (final category in ['Household', 'Family', 'Food']) {
      await _press(tester, RegExp('^Category, '));
      await tester.pumpAndSettle();
      await _staysPut(tester, category, () => _press(tester, category), boxes);
    }
  });

  _onEveryWindow('a tap on a question’s bar moves nothing', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await tap(tester, RegExp('^Inbox'));
    await _bring(tester, _area(RegExp('^Moved to yourself')));
    await tap(tester, RegExp('^Moved to yourself'));
    final bars = find.bySemanticsLabel(RegExp(r'^\d+ of 5 answered$'));
    final place = tester.getRect(bars);
    await _staysPut(tester, 'a bar', () => tester.tapAt(place.centerRight - const Offset(4, 0)), {
      'the bars': bars,
      'Later': _area('Later'),
    });
  });

  _onEveryWindow('choosing what an entry was moves nothing', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await tap(tester, 'Activity');
    await tap(tester, RegExp('^Shwapno, Food, ৳1,860'));
    final choices = {
      'Spending': _area('Spending'),
      'I lent it': _area('I lent it'),
      'My own account': _area('My own account'),
    };
    await _staysPut(tester, 'I lent it', () => _press(tester, 'I lent it'), choices);
    expect(words('Not counted as spending. Shows under “Owed to you”.'), findsOneWidget);
    await _staysPut(tester, 'Work cost', () => _press(tester, 'Work cost'), choices);
    expect(words('Not counted as spending. Shows under “Office owes”.'), findsOneWidget);
    await _staysPut(tester, 'Spending', () => _press(tester, 'Spending'), choices);
  });

  _onEveryWindow('answering whether the office paid back leaves the next question where it is', (
    tester,
    size,
    text,
  ) async {
    await openApp(tester, data: withWorkCost, size: size, textScale: text);
    await tap(tester, RegExp('^Inbox'));
    final answer = RegExp('^Yes, paid back');
    await _bring(tester, _area(answer));
    final below = {'the question': _area(answer)};
    await _staysPut(tester, 'Yes', () => _press(tester, answer), below);
    await _staysPut(tester, 'Undo', () => _press(tester, 'Undo'), below);
  });

  _onEveryWindow('splitting an entry, and making it one again, moves no row on its page (T13)', (
    tester,
    size,
    text,
  ) async {
    await openApp(tester, size: size, textScale: text);
    await tap(tester, 'Activity');
    await tap(tester, RegExp('^Shwapno, Food, ৳1,860'));
    final rows = {'Amount': _area(RegExp('^Amount')), 'Date': _area(RegExp('^Date')), 'Split': _area(RegExp('^Split'))};
    void split(List<Part> parts) {
      final store = MoneyScope.read(tester.element(find.byType(Navigator).last));
      final entry = store.now.entries.firstWhere((e) => e.name == 'Shwapno' && e.amount == taka(1860));
      store.change(store.now.withChanged(entry, entry.copyWith(parts: parts)));
    }

    await _staysPut(tester, 'a split', () async => split([Part('Household', taka(500))]), rows);
    expect(_area(RegExp('^Split, 2 parts')), findsOneWidget);
    await _staysPut(tester, 'making it one again', () async => split(const []), rows);
  });

  _onEveryWindow('searching for the entry a part goes with moves nothing above the list (T13)', (
    tester,
    size,
    text,
  ) async {
    await openApp(tester, size: size, textScale: text);
    final money = MoneyScope.read(tester.element(find.byType(Navigator).last)).now;
    final entry = money.entries.firstWhere((e) => e.name == 'Shwapno' && e.amount == taka(1860));
    openFullPage(
      tester.element(find.byType(Navigator).last),
      LinkPage(entry, linked: money.linkChoices(entry).first.id, onLink: (_) {}),
    );
    await tester.pumpAndSettle();
    final above = {'the search': find.byType(SearchField).last, 'Unlink': _area(RegExp('^Unlink'))};
    for (final typed in ['a', 'no such shop', '']) {
      await _staysPut(tester, '"$typed"', () async {
        await tester.enterText(find.byType(EditableText).last, typed);
        await tester.pumpAndSettle();
      }, above);
    }
  });

  _onEveryWindow('answering whether a friend paid back leaves the next question where it is', (
    tester,
    size,
    text,
  ) async {
    await openApp(tester, data: withLoan, size: size, textScale: text);
    await tap(tester, RegExp('^Inbox'));
    final answer = RegExp('^Yes, paid back');
    await _bring(tester, _area(answer));
    final below = {'the question': _area(answer)};
    await _staysPut(tester, 'Yes', () => _press(tester, answer), below);
    await _staysPut(tester, 'Undo', () => _press(tester, 'Undo'), below);
  });

  _onEveryWindow('answering whether two shop names are one shop moves nothing (C31)', (tester, size, text) async {
    await openApp(tester, data: withSameShop, size: size, textScale: text);
    await tap(tester, RegExp('^Inbox'));
    final below = {'the question': _area(RegExp('^One shop'))};
    await _staysPut(tester, 'Same shop', () => _press(tester, 'Same shop'), below);
    await _staysPut(tester, 'Undo', () => _press(tester, 'Undo'), below);
  });

  _onEveryWindow('saying a new card is the same card moves nothing above it', (tester, size, text) async {
    Map<String, Object?> found(String id, String tail, {required bool isCard}) => {
      'id': id,
      'key': 'new_account:$tail',
      'type': 'new_account',
      'detail': {
        'tail': tail,
        'sender': 'alerts@bank.example',
        'messages': 4,
        'name': isCard ? 'Sample card' : 'Sample bank',
        'isCard': isCard,
        if (isCard) 'sameSender': ['card'],
      },
    };
    final asked = readMoney(
      Tables({
        'accounts': [
          {
            'id': 'card',
            'name': 'BRAC card',
            'type': 'card',
            'status': 'open',
            'tails': ['1234'],
          },
        ],
        'questions': [found('bank', '5555', isCard: false), found('new card', '9876', isCard: true)],
      }),
      today: day(2026, 12, 29),
    ).questions;
    await openApp(
      tester,
      data: december.copyWith(questions: [...december.questions, ...asked]),
      size: size,
      textScale: text,
    );
    await tap(tester, RegExp('^Finish setting up'));
    await tap(tester, RegExp('^Check '));
    // Pressed where it is: scrolling first would make a shorter page move up.
    final link = RegExp('^Same card as BRAC card');
    final above = {'the title': words('Starting amounts'), 'the first box': find.byType(TakaBox)};
    await _staysPut(tester, 'Same card', () => _press(tester, link), above);
    await _staysPut(tester, 'Undo', () => _press(tester, 'Undo'), above);
  });

  _onEveryWindow('choosing the kind of a new investment moves nothing', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await tap(tester, 'Accounts');
    final add = RegExp('^Add an investment');
    await _bring(tester, _area(add));
    await _press(tester, add);
    await tester.pumpAndSettle();
    final page = {
      'the kinds': _segments,
      'the name': find.byType(TextBox),
      'the button': find.text('Next, the amount'),
    };
    for (final kind in ['PF', 'Has an end', 'Other', 'Monthly']) {
      await _staysPut(tester, kind, () => _press(tester, kind), page);
    }
  });

  _onEveryWindow('picking several entries in Activity moves nothing', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await tap(tester, 'Activity');
    final list = {'the first card': words('Today'), 'the kinds': _segments};
    await _staysPut(tester, 'Select', () => _press(tester, 'Select'), list);
    await _staysPut(
      tester,
      'a tick',
      () => tester.tap(find.ancestor(of: find.byType(TickBox).first, matching: find.byType(TapArea)).first),
      list,
    );
    await _staysPut(tester, 'Done', () => _press(tester, 'Done'), list);
  });

  _onEveryWindow('choosing several questions in the Inbox moves nothing', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await tap(tester, RegExp('^Inbox'));
    final list = {
      'the first card': find.byType(TodoCard).first,
      'the second card': find.byType(TodoCard).at(1),
      'the count': find.byType(CountBadge),
    };
    await _staysPut(tester, 'Choose', () => _press(tester, 'Choose'), list);
    await _staysPut(tester, 'a tick', () => _press(tester, RegExp('^Paid twice')), list);
    await _staysPut(tester, 'Choose all', () => _press(tester, RegExp('^Choose all')), list);
    await _staysPut(tester, 'Done', () => _press(tester, 'Done'), list);
  });

  _onEveryWindow('ticking a trip’s payment moves nothing', (tester, size, text) async {
    await openApp(tester, data: withTrip, size: size, textScale: text);
    await tap(tester, 'Activity');
    await tap(tester, 'Label payments');
    await _bring(tester, _area(RegExp('^Sample Market')));
    final list = {'the payment': _area(RegExp('^Sample Market')), 'the next one': _area(RegExp('^Sample Taxi'))};
    await _staysPut(tester, 'a tick', () => _press(tester, RegExp('^Sample Market')), list);
  });

  _onEveryWindow('opening a payment on a label\'s page moves nothing', (tester, size, text) async {
    await openApp(tester, data: withFees, size: size, textScale: text);
    await tap(tester, 'Activity');
    await tester.enterText(find.byType(EditableText).first, 'sample app');
    await tester.pumpAndSettle();
    await tap(tester, RegExp('^Sample applications'));
    final list = {'the first payment': _area(RegExp('^Sample College')).first};
    await _staysPut(tester, 'a tap', () => _press(tester, RegExp('^Sample College')), list);
  });

  _onEveryWindow('answering a quiet bank moves nothing above it', (tester, size, text) async {
    await openApp(tester, data: withQuiet, size: size, textScale: text);
    await tap(tester, RegExp('^Inbox'));
    final list = {'the first card': find.byType(TodoCard).first};
    await _staysPut(tester, 'Didn’t use it', () => _press(tester, 'Didn’t use it'), list);
  });

  _onEveryWindow('answers stay under the thumb from question to question', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await tap(tester, RegExp('^Inbox'));
    if (size.width < 600 && (size.height < 800 || text > 1.4)) return; // there the page scrolls
    await _bring(tester, _area(RegExp('^Moved to yourself')));
    await tap(tester, RegExp('^Moved to yourself'));
    double lowest() => tester.getBottomLeft(find.byType(AnswerTiles)).dy;
    final first = lowest();
    for (var i = 0; i < 4; i++) {
      await _staysPut(tester, 'Later', () => _press(tester, 'Later'), {'Later': _area('Later')});
      expect(lowest(), closeTo(first, 0.01));
    }
    await _staysPut(tester, 'an answer', () => _press(tester, RegExp('^Yes')), {'Later': _area('Later')});
    expect(lowest(), closeTo(first, 0.01));
  });

  _onEveryWindow('leaving someone out of a shared bill moves nothing', (tester, size, text) async {
    final dinner = december.entries.firstWhere((e) => e.name == 'Sultan’s Dine').id;
    await openApp(
      tester,
      data: december.copyWith(questions: [sharedDinner(dinner)]),
      size: size,
      textScale: text,
    );
    await tap(tester, RegExp('^Inbox'));
    await tap(tester, RegExp('^Shared'));
    await _staysPut(tester, 'a tick', () => _press(tester, RegExp('^Colleague 3')), {
      'the first person': _area(RegExp('^Colleague 1')),
      'the answers': find.byType(AnswerTiles),
    });
  });

  _onEveryWindow('a wrong passcode moves nothing', (tester, size, text) async {
    final lock = Lock(KeptWhileOpen(), rounds: 1);
    await lock.choose('274910');
    lock.close();
    await openApp(tester, lock: lock, size: size, textScale: text);
    await _staysPut(tester, 'a wrong passcode', () async {
      for (var i = 0; i < 6; i++) {
        await tester.tap(button('1').last);
        await tester.pump();
      }
    }, {'the title': find.text('Sumbeam is locked'), 'the keys': find.byType(NumberPad)});
    expect(find.textContaining('That isn’t it'), findsOneWidget);
  });

  _onEveryWindow('a bill password that doesn’t open it moves nothing', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await tap(tester, 'Accounts');
    await _bring(tester, _area(RegExp('^BRAC card,')));
    await _press(tester, RegExp('^BRAC card,'));
    await tester.pumpAndSettle();
    await scrollTo(tester, button(RegExp('^Bill password')));
    await _press(tester, RegExp('^Bill password'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).last, 'wrong');
    await _staysPut(tester, 'a wrong bill password', () async {
      await _press(tester, 'Change');
    }, {'the box': find.byType(EditableText).last, 'Forget': button('Forget').last});
    expect(find.textContaining('That didn’t open it'), findsOneWidget);
  });

  _onEveryWindow('the first page’s picture moves nothing while it plays', (tester, size, text) async {
    await openSetup(tester, size: size, textScale: text, settle: false);
    await tester.pump();
    await _staysPut(tester, 'the picture', () => tester.pump(const Duration(seconds: 2)), {
      'the name': find.text('Sumbeam'),
      'Google': button('Continue with Google'),
      'email': button('Continue with email'),
      'without an account': button('Start without an account'),
    });
  });

  _onEveryWindow('a problem with an email address moves nothing', (tester, size, text) async {
    await openSetup(tester, size: size, textScale: text);
    await tap(tester, 'Continue with email');
    await _staysPut(tester, 'half an address', () => tester.tap(button('Send the code')), {
      'the box': find.byType(TextBox),
      'the button': button('Send the code'),
    });
    expect(find.text('Type your whole email address.'), findsOneWidget);
  });

  _onEveryWindow('a name that is taken moves nothing', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await tap(tester, 'Accounts');
    await _bring(tester, _area(RegExp('Add an account')));
    await _press(tester, RegExp('Add an account'));
    await tester.pumpAndSettle();
    final parts = {'the box': find.byType(TextBox).first, 'the kinds': _area('MFS')};
    // Typing scrolls the box into sight first, which is no jump.
    await tester.showKeyboard(find.byType(TextBox).first);
    await tester.pumpAndSettle();
    await _staysPut(tester, 'a taken name', () => tester.enterText(find.byType(TextBox).first, 'bKash'), parts);
    expect(find.text('You already have an account with this name.'), findsOneWidget);
    for (final kind in ['Credit card', 'MFS', 'Cash', 'Bank']) {
      await _staysPut(tester, kind, () => _press(tester, kind), parts);
    }
    for (final name in ['BRAC', 'Some other bank', 'visa', '12345', '']) {
      await _staysPut(tester, 'typing $name', () => tester.enterText(find.byType(TextBox).first, name), parts);
    }
  });

  _onEveryWindow('choosing a card moves nothing', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await tap(tester, 'Accounts');
    await _bring(tester, _area(RegExp('Add an account')));
    await _press(tester, RegExp('Add an account'));
    await tester.pumpAndSettle();
    await _press(tester, 'Credit card');
    await tester.showKeyboard(find.byType(TextBox).first);
    await tester.enterText(find.byType(TextBox).first, 'BRAC');
    await tester.pumpAndSettle();
    await _press(tester, 'BRAC Bank');
    await _bring(tester, _area('Next'));
    await _press(tester, 'Next');
    await tester.pumpAndSettle();
    final parts = {'the box': find.byType(TextBox).first, 'the bank': find.text('BRAC Bank').first};
    await tester.showKeyboard(find.byType(TextBox).first);
    await tester.pumpAndSettle();
    for (final name in ['Visa', 'Visa Signature', 'An MoU card', '12345', 'BRAC card', '']) {
      await _staysPut(tester, 'typing $name', () => tester.enterText(find.byType(TextBox).first, name), parts);
    }
  });

  _onEveryWindow('another kind or name for an account moves nothing', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await tap(tester, 'Accounts');
    await _bring(tester, _area(RegExp('^BRAC card,')));
    await _press(tester, RegExp('^BRAC card,'));
    await tester.pumpAndSettle();
    await scrollTo(tester, button(RegExp('^Edit this account')));
    await _press(tester, RegExp('^Edit this account'));
    await tester.pumpAndSettle();
    final parts = {'the kinds': _area('MFS'), 'the merge row': _area(RegExp('^Merge with another account'))};
    for (final kind in ['Bank', 'MFS', 'Cash']) {
      await _staysPut(tester, kind, () => _press(tester, kind), parts);
    }
    // Typing scrolls the box into sight first, which is no jump.
    await tester.showKeyboard(find.byType(TextBox).first);
    await tester.pumpAndSettle();
    for (final name in ['BRAC Bank', 'Another name']) {
      await _staysPut(tester, name, () => tester.enterText(find.byType(TextBox).first, name), parts);
    }
  });

  _onEveryWindow('switches in Settings move nothing', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    for (final (page, switches, last) in [
      ('Your money, ', ['Cash. ', 'Investment values. '], 'Investment values. '),
      ('Reminders, ', ['Bills, 1 day before. ', 'Inbox once a day. '], 'A bank goes quiet. '),
    ]) {
      await tap(tester, size.width < 600 ? 'Settings and your account' : RegExp('^Settings'));
      await _bring(tester, _area(RegExp(page)));
      await _press(tester, RegExp(page));
      await tester.pumpAndSettle();
      await _bring(tester, _area(RegExp(last)));
      for (final name in [...switches, ...switches]) {
        await _staysPut(tester, name, () => _press(tester, RegExp(name)), {'the last switch': _area(RegExp(last))});
      }
      await backToTabs(tester);
      await tap(tester, 'Home');
    }
  });

  // On a wide screen Settings is in the menu, and a new place clears the notice.
  for (final (size, text) in _windows.where((w) => w.$1.width < 600)) {
    testWidgets('a notice stays put while Settings opens and closes, ${size.width.round()} wide, text $text', (
      tester,
    ) async {
      await openApp(tester, size: size, textScale: text);
      MoneyScope.read(tester.element(find.byType(NoticeBar))).say('Saved');
      await tester.pumpAndSettle();
      final place = tester.getRect(words('Saved'));
      await tap(tester, 'Settings and your account');
      expect(tester.getRect(words('Saved')), place, reason: 'on Settings');
      await tap(tester, 'Back');
      expect(tester.getRect(words('Saved')), place, reason: 'back on Home');
    });
  }

  _onEveryWindow('answering the reminders sheet moves nothing behind it', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text, reminders: FakePhone());
    expect(find.text('Allow reminders?'), findsOneWidget);
    await _staysPut(tester, 'Not now', () => _press(tester, 'Not now'), {'Home': _area('Home')});
  });

  _onEveryWindow('checking Gmail now moves nothing', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await tap(tester, size.width < 600 ? 'Settings and your account' : RegExp('^Settings'));
    await _bring(tester, _area(RegExp('^Email and SMS')));
    await _press(tester, RegExp('^Email and SMS'));
    await tester.pumpAndSettle();
    await _staysPut(tester, 'Check now', () => _press(tester, RegExp('^Last checked')), {
      'the next row': _area(RegExp('^Read emails from')),
      'SMS': _area(RegExp('^Paste an SMS')),
    });
  });

  _onEveryWindow('turning the passcode off moves nothing above it', (tester, size, text) async {
    final lock = Lock(KeptWhileOpen(), rounds: 1);
    await lock.choose('274910');
    lock.open('274910');
    await openApp(tester, size: size, textScale: text, lock: lock);
    await tap(tester, size.width < 600 ? 'Settings and your account' : RegExp('^Settings'));
    await _bring(tester, _area(RegExp('^Privacy and security')));
    await _press(tester, RegExp('^Privacy and security'));
    await tester.pumpAndSettle();
    await _bring(tester, _area(RegExp('^Ask for a passcode')));
    await _staysPut(tester, 'the switch', () => _press(tester, RegExp('^Ask for a passcode')), {
      'the switch': _area(RegExp('^Ask for a passcode')),
      'your data': _area(RegExp('^Download my entries')),
    });
    expect(lock.hasPasscode, isFalse);
  });

  _onEveryWindow('Face ID that stops for a while moves nothing on the lock', (tester, size, text) async {
    await openApp(
      tester,
      lock: await lockedWithFace([FaceAnswer.no, FaceAnswer.lockedOut]),
      size: size,
      textScale: text,
    );
    await _staysPut(tester, 'Face ID stopping', () => _press(tester, 'Use Face ID'), {
      'the title': find.text('Sumbeam is locked'),
      'the keys': find.byType(NumberPad),
      'Use Face ID': _area('Use Face ID'),
    });
    expect(find.text('Face ID is off for now. Type your passcode.'), findsOneWidget);
  });

  _onEveryWindow('turning Face ID on and off moves nothing', (tester, size, text) async {
    final lock = Lock(KeptWhileOpen(), rounds: 1, face: FakeFace([FaceAnswer.yes]));
    await lock.choose('274910');
    await openApp(tester, size: size, textScale: text, lock: lock);
    await tap(tester, size.width < 600 ? 'Settings and your account' : RegExp('^Settings'));
    await _bring(tester, _area(RegExp('^Privacy and security')));
    await _press(tester, RegExp('^Privacy and security'));
    await tester.pumpAndSettle();
    await _bring(tester, _area(RegExp('^Unlock with Face ID')));
    final rows = {
      'the Face ID switch': _area(RegExp('^Unlock with Face ID')),
      'the passcode switch': _area(RegExp('^Ask for a passcode')),
    };
    await _staysPut(tester, 'Face ID on', () => _press(tester, RegExp('^Unlock with Face ID')), rows);
    expect(lock.faceUnlock, 'Face ID');
    await _staysPut(tester, 'the passcode off', () => _press(tester, RegExp('^Ask for a passcode')), rows);
    expect(lock.faceUnlock, isNull, reason: 'Face ID goes with the passcode');
  });

  _onEveryWindow('trying colours moves nothing', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    await tap(tester, size.width < 600 ? 'Settings and your account' : RegExp('^Settings'));
    for (final page in ['Appearance, ', 'Your own colours']) {
      await _bring(tester, _area(RegExp(page)));
      await _press(tester, RegExp(page));
      await tester.pumpAndSettle();
    }
    await _bring(tester, words('Sumbeam sets how dark each shade is, so text stays easy to read.'));
    for (final colour in ['Red', 'Blue', 'Green', 'Orange']) {
      await _staysPut(tester, colour, () => _press(tester, colour), {
        'the colours': _area('Red'),
        'the main button': find.byWidgetPredicate(
          (w) => w is BigButton && RegExp('^(Use these|Pick the)').hasMatch(w.name),
          skipOffstage: false,
        ),
      });
    }
  });

  _onEveryWindow('moving the money here keeps the bar, its line and the buttons in place', (tester, size, text) async {
    await openApp(tester, size: size, textScale: text);
    final step = ValueNotifier<MoveStep>(moveSteps[2]);
    await openMoveHere(tester, step);
    final steady = {
      'bar': find.byType(ProgressBar),
      'line': find.byType(SteadyText),
      'Cancel or Later': find.byType(BigButton).last,
      'title': find.text('Moving your money here'),
    };
    for (final shown in moveSteps.skip(3).take(4)) {
      await _staysPut(tester, '${shown.runtimeType}', () async => step.value = shown, steady);
    }
  });

  testWidgets('making the menu narrow or wide, and opening Settings from it, moves nothing in the menu', (
    tester,
  ) async {
    for (final size in const [Size(1280, 800), Size(1440, 900)]) {
      await openApp(tester, size: size, device: DeviceKind.computer);
      Finder icon(AppIcon icon) => find.descendant(
        of: find.byType(SideMenu),
        matching: find.byWidgetPredicate((w) => w is LineIcon && w.icon == icon),
      );
      final places = {'the collapse button': icon(AppIcon.panel), 'the Settings circle': icon(AppIcon.person)};
      await _staysPut(tester, 'collapsing', () => _press(tester, 'Collapse the menu'), places);
      await _staysPut(tester, 'opening Settings', () => _press(tester, RegExp('^Settings')), {
        ...places,
        'Add an entry': _area('Add an entry'),
      });
      await _staysPut(tester, 'expanding', () => _press(tester, 'Expand the menu'), places);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the keys window and answering with a key move nothing beside the Inbox on a computer', (tester) async {
    for (final (size, text) in const [(Size(1280, 800), 1.0), (Size(1440, 900), 2.0)]) {
      await openApp(tester, size: size, textScale: text, device: DeviceKind.computer);
      await _press(tester, RegExp('^Inbox'));
      await tester.pumpAndSettle();
      final top = {'Later': _area('Later'), 'Keys': _area('Keys')};
      await _staysPut(tester, 'the keys window', () async {
        await _press(tester, 'Keys');
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      }, top);
      await _staysPut(tester, 'answering with 1', () => tester.sendKeyEvent(LogicalKeyboardKey.digit1), top);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the Settings row in the menu is filled only while Settings is open', (tester) async {
    await openApp(tester, size: const Size(1280, 800), device: DeviceKind.computer);
    // The circle has its own colour, so look at the row only: the outermost Container.
    Color? rowFill() =>
        (tester
                    .widget<Container>(
                      find.descendant(of: _area(RegExp('^Settings')), matching: find.byType(Container)).first,
                    )
                    .decoration
                as BoxDecoration?)
            ?.color;
    expect(rowFill(), isNull, reason: 'Home is open, so Settings must not look chosen');
    await _press(tester, RegExp('^Settings'));
    await tester.pumpAndSettle();
    expect(rowFill(), isNotNull);
  });
}

/// Syncs, and can't reach our server to delete the locked copy.
class _NoInternet extends MadeUpServer {
  _NoInternet() : super(speed: Duration.zero);

  @override
  Future<void> stopSyncEverywhere() async => throw ServerProblem.noInternet;
}
