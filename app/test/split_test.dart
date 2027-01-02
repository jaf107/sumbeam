import 'package:flutter/widgets.dart' hide Row;
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/entries/parts_page.dart';
import 'package:sumbeam/loading/read_money.dart';
import 'package:sumbeam/loading/rows.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/money/split.dart';
import 'package:sumbeam/money/taka.dart';
import 'package:sumbeam/months/month_numbers.dart';
import 'package:sumbeam/saving/changes_between.dart';
import 'package:sumbeam/saving/entry_text.dart';
import 'package:sumbeam/saving/saved.dart';
import 'package:sumbeam/shared/open_page.dart';

import 'support.dart';

/// Everything here is invented. Splitting an entry into parts (T13).
Entry _entry(String id, int amount, {String name = 'Zibbo Quarn', String category = 'Family', int date = 20}) => Entry(
  id: id,
  kind: EntryKind.spent,
  day: day(2026, 12, date),
  name: name,
  category: category,
  amount: taka(amount),
  account: 'Bank',
  source: EntrySource.sms,
);

final _split = _entry('split', 12000).copyWith(parts: [Part('Travel', taka(3000), goesWith: 'passport')]);
final _passport = _entry('passport', 5750, name: 'Passport office', category: 'Travel', date: 14);

MyMoney _money(List<Entry> entries) => MyMoney(today: day(2026, 12, 25), accounts: const [], entries: entries);

Tables _tables(List<Row> entryCategories) => Tables({
  'accounts': [
    {'id': 'bank', 'name': 'Bank', 'type': 'bank', 'status': 'open'},
  ],
  'shown_entries': [
    {
      'id': 'split',
      'key': 'key-split',
      'kind': 'spend',
      'from_account': 'bank',
      'amount_minor': taka(2000),
      'currency': 'BDT',
      'happened_at': '2026-12-20T08:00:00Z',
      'party': 'ZIBBO QUARN',
      'source': 'message',
      'changed': <String>[],
    },
  ],
  'categories': [
    {'id': 'f', 'name': 'Family'},
    {'id': 't', 'name': 'Travel'},
  ],
  'entry_categories': entryCategories,
});

void main() {
  setUpAll(loadFonts);

  test('each part counts in its own category, and the entry’s own category holds the rest', () {
    final money = _money([_split, _passport]);
    expect(_split.shares, [('Family', taka(9000)), ('Travel', taka(3000))]);
    expect(MonthNumbers(money).total.spent, taka(17750));
    expect(_split.categories, 'Family, Travel');
    expect(_split.byShare.map((e) => (e.category, e.amount, e.wholeOfSplit)), [
      ('Family', taka(9000), taka(12000)),
      ('Travel', taka(3000), taka(12000)),
    ]);
    // A friend's payback comes off the entry's own category.
    expect(_split.copyWith(paidBack: taka(1000)).shares.first, ('Family', taka(8000)));
  });

  test('only spending that is not a loan keeps its parts, and a part never repeats the category', () {
    expect(_split.copyWith(kind: EntryKind.moved).isSplit, isFalse);
    expect(_split.copyWith(loan: Loan.lent).isSplit, isFalse);
    expect(_split.copyWith(note: 'x').isSplit, isTrue);
    expect(_split.copyWith(category: 'Travel').parts, isEmpty);
  });

  test('a part goes with nearby spending, both pages know it, and a part may take all but ৳0.01', () {
    final money = _money([_split, _passport, _entry('far', 100, name: 'Far away').copyWith(day: day(2026, 11, 1))]);
    expect(money.linkChoices(_split).map((e) => e.id), ['passport', 'far'], reason: 'nearest first, however old');
    expect(money.goingWith(_passport).single.$1.id, 'split');
    expect(money.mostFor(_split), taka(9000) - 1, reason: 'more parts');
    expect(money.mostFor(_split, part: _split.parts.single), taka(12000) - 1, reason: 'changing Travel');
  });

  test('a split is saved as one row per part, with the link, and keeps the entry as spending', () {
    final before = readMoney(_tables([]), today: day(2026, 12, 25));
    final entry = before.entries.single;
    final after = before.withChanged(entry, entry.copyWith(category: 'Family', parts: [Part('Travel', taka(500))]));
    final changes = changesBetween(before, after, Saved.from(_tables([]), before), now: DateTime.utc(2026, 12, 25));
    final rows = [for (final c in changes.where((c) => c.table == 'entry_categories')) (c.what, c.row)];
    expect((rows.first.$1, rows.first.$2['entry_id']), ('delete', 'split'));
    expect(rows.skip(1).map((r) => (r.$2['category'], r.$2['is_rest'])), [('Family', true), ('Travel', false)]);
    final correction = changes.firstWhere((c) => c.table == 'corrections').row;
    expect(correction['changed'], contains('kind'), reason: 'a new reading never makes it a move');
  });

  test('the parts are read back, and when they are more than the entry the Inbox asks', () {
    final money = readMoney(
      _tables([
        {'entry_id': 'split', 'category_id': 'f', 'amount_minor': taka(12000), 'is_rest': true},
        {'entry_id': 'split', 'category_id': 't', 'amount_minor': taka(3000), 'is_rest': false},
      ]),
      today: day(2026, 12, 25),
    );
    final entry = money.entries.single;
    expect((entry.category, entry.parts.single.category, entry.partsTooMuch), ('Family', 'Travel', true));
    expect(entry.shares, [('Family', taka(2000))], reason: 'all of it counts as Family until answered');
    final question = money.questions.single;
    expect(question.id, partsQuestion(entry));
    expect(question.title, 'Zibbo Quarn is now ৳2,000. The other parts are ৳3,000.');
    expect([for (final a in question.answers) a.name], ['Make it one again', 'Change the parts']);
    final one = money.withAnswer(question.id, question.answers.first);
    expect(one.entries.single.isSplit, isFalse);
    expect(one.withoutAnswer(question.id).entries.single.isSplit, isTrue, reason: 'Undo');
    final looked = money.withAnswer(question.id, question.answers.last);
    expect(identical(looked.entries.single, entry), isTrue, reason: '“Change the parts” changes nothing by itself');
  });

  test('a split typed without internet is kept on this phone with its parts', () {
    final typed = _split.copyWith(source: EntrySource.typed);
    final kept = EntryText.fromKept(typed.toKept());
    expect(
      (kept.parts.single.category, kept.parts.single.amount, kept.parts.single.goesWith),
      ('Travel', taka(3000), 'passport'),
    );
  });

  testWidgets('a part is added from the entry page, and the split page shows both parts', (tester) async {
    await openApp(tester);
    await tap(tester, 'Activity');
    await tap(tester, RegExp('^Shwapno, Food, ৳1,860'));
    await tap(tester, RegExp('^Split, One category'));
    for (final digit in '500'.split('')) {
      await tester.tap(button(digit));
    }
    await tester.pumpAndSettle();
    expect(find.text('Food keeps ৳1,360.'), findsOneWidget);
    await tap(tester, 'Next');
    await tap(tester, RegExp('^Household'));
    expect(find.text('৳500 is now Household'), findsOneWidget);
    expect(words('Split ৳1,860'), findsOneWidget);
    expect(button(RegExp(r'^Food, The rest, ৳1,360')), findsOneWidget);
    expect(button(RegExp(r'^Household.*৳500')), findsOneWidget);
    await tap(tester, 'Back');
    expect(button(RegExp('^Category, Food, Household')), findsOneWidget);
    expect(button(RegExp('^Split, 2 parts')), findsOneWidget);
  });

  testWidgets('a part is linked to an old entry by searching for it, and unlinked again', (tester) async {
    final near = [for (var i = 1; i <= 24; i++) _entry('near$i', 100 + i, name: 'Near shop $i', date: i)];
    final old = _entry('old', 4321, name: 'Old visa office', category: 'Travel').copyWith(day: day(2026, 3, 2));
    final split = _split.copyWith(parts: [Part('Travel', taka(3000))]);
    await openApp(tester, data: _money([split, ...near, old]));
    openPage(tester.element(find.byType(Navigator).last), const PartsPage('split'));
    await tester.pumpAndSettle();
    await tap(tester, RegExp('^Travel.*৳3,000'));
    await tap(tester, RegExp('^Goes with'));
    expect(words('The nearest 20 of 25'), findsOneWidget);
    expect(button(RegExp('^Old visa office')), findsNothing);
    await tester.enterText(find.byType(EditableText).last, 'visa');
    await tester.pumpAndSettle();
    await tap(tester, RegExp('^Old visa office'));
    expect(button(RegExp('^Travel, Goes with Old visa office, 2 Mar')), findsOneWidget);
    await tap(tester, RegExp('^Travel, Goes with'));
    await tap(tester, RegExp('^Goes with, '));
    await tap(tester, RegExp('^Unlink, Old visa office'));
    expect(button(RegExp('^Travel.*Old visa')), findsNothing);
  });
}
