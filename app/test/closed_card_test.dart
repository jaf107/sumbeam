import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/loading/read_money.dart';
import 'package:sumbeam/loading/rows.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/quiet.dart';
import 'package:sumbeam/saving/changes_between.dart';
import 'package:sumbeam/saving/saved.dart';

import 'support.dart';

/// Closing a card and opening it again, as it is saved and loaded (CC23). Everything here is invented.
void main() {
  final tables = Tables({
    'accounts': [
      {'id': 'card', 'name': 'Sample card', 'type': 'card', 'status': 'open'},
    ],
  });
  final money = readMoney(tables, today: day(2026, 12, 30));
  final now = DateTime.utc(2026, 12, 30, 9);

  Row saved(DateTime? closedOn, {bool fromClosed = false}) {
    final before = fromClosed ? money.withClosed('Sample card', day(2026, 12, 1)) : money;
    final after = before.withClosed('Sample card', closedOn);
    return changesBetween(before, after, Saved.from(tables, money), now: now).single.row;
  }

  test('closed today is saved as now, so a purchase from earlier today never asks', () {
    expect(saved(day(2026, 12, 30)), {'id': 'card', 'status': 'closed', 'status_at': '2026-12-30T09:00:00.000Z'});
  });

  test('closed on an earlier day starts at its midnight in Dhaka, and loads as that day', () {
    final row = saved(day(2026, 12, 20));
    expect(row['status_at'], '2026-12-19T18:00:00.000Z');
    final loaded = readMoney(
      Tables({
        'accounts': [
          {...tables['accounts'].single, ...row},
        ],
      }),
      today: day(2026, 12, 30),
    );
    expect(loaded.accounts.single.closedOn, day(2026, 12, 20));
  });

  test('opening it again saves it as open', () {
    expect(saved(null, fromClosed: true), {'id': 'card', 'status': 'open', 'status_at': null});
  });

  test('a closed card never counts as a bank that went quiet', () {
    final quiet = withQuiet.quietSources(withQuiet.today);
    expect(quiet, isNotEmpty);
    final name = quiet.first.account.name;
    final closed = withQuiet.withClosed(name, day(2026, 12, 1));
    expect(closed.quietSources(withQuiet.today).where((q) => q.account.name == name), isEmpty);
  });
}
