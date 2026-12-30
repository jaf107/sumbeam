import '../money/my_money.dart';
import 'read_accounts.dart';
import 'read_entries.dart';
import 'read_plans.dart';
import 'read_questions.dart';
import 'read_settings.dart';
import 'read_sources.dart';
import 'read_statements.dart';
import 'rows.dart';

/// Puts everything the server sent together into what the screens show. It asks nothing and changes nothing,
/// so a test can hand it any rows.
MyMoney readMoney(Tables tables, {required DateTime today}) {
  final accounts = ReadAccounts(tables);
  final entries = ReadEntries(tables, accounts.names);
  final plans = ReadPlans(tables, accounts.names);
  final accountsShown = accounts.all;
  final found = entries.all;
  final questions = ReadQuestions(tables, found, accounts.names, accountsShown).all;
  final held = {
    for (final question in questions)
      for (final entry in question.holds) entry.id,
  };
  final all = [...found.where((e) => !held.contains(e.id))];
  final money = MyMoney(
    today: today,
    accounts: accountsShown,
    entries: all,
    questions: questions,
    learned: entries.learned,
    settings: readSettings(tables),
    sources: readSources(tables, all, today),
    bills: plans.bills,
    // ponytail: worked out when the money is read or the fund changes. A salary confirmed now shows after the next load.
    investments: [for (final one in plans.investments) one.withMonthsAdded(all, today)],
    asksAgainOn: plans.asksAgainOn,
    statements: readStatements(tables, accounts.names),
  );
  return money.copyWith(expected: plans.expected(money.mainAccount));
}
