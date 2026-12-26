import '../money/my_money.dart';
import 'read_accounts.dart';
import 'read_entries.dart';
import 'read_plans.dart';
import 'read_settings.dart';
import 'read_sources.dart';
import 'rows.dart';

/// Puts everything the server sent together into what the screens show. It asks nothing and changes nothing,
/// so a test can hand it any rows.
MyMoney readMoney(Tables tables, {required DateTime today}) {
  final accounts = ReadAccounts(tables);
  final entries = ReadEntries(tables, accounts.names);
  final plans = ReadPlans(tables, accounts.names);
  final all = entries.all;
  final money = MyMoney(
    today: today,
    accounts: accounts.all,
    entries: all,
    learned: entries.learned,
    settings: readSettings(tables),
    sources: readSources(tables, all, today),
    bills: plans.bills,
    investments: plans.investments,
    asksAgainOn: plans.asksAgainOn,
  );
  return money.copyWith(expected: plans.expected(money.mainAccount));
}
