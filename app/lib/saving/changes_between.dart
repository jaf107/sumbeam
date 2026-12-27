import '../money/my_money.dart';
import 'change.dart';
import 'save_accounts.dart';
import 'save_entries.dart';
import 'save_plans.dart';
import 'save_settings.dart';
import 'saved.dart';

/// Compares the money before and after a tap, and lists what the server has to change.
///
/// This way the screens never think about saving, and Undo needs nothing special: it is one more change.
List<Change> changesBetween(MyMoney before, MyMoney after, Saved saved, {required DateTime now}) {
  final moment = now.toUtc().toIso8601String();
  final accounts = SaveAccounts(before, after, saved, moment);
  // Editing or merging an account is a tap of its own. The entries only go by another name then, so they stay as they
  // are on the server.
  final edits = accounts.edits;
  if (edits.isNotEmpty) {
    saved.takeNamesFrom(after);
    return edits;
  }
  final entries = SaveEntries(before, after, saved, moment);
  // The order matters: a row can only point at one that is there already.
  final accountRows = accounts.accounts;
  final entryRows = entries.all;
  return [
    ...accountRows,
    ...entryRows,
    ...accounts.amounts(entries.added),
    ...accounts.cards,
    ...SavePlans(before, after, saved, moment).all,
    ...entries.investmentLinks,
    ...saveSettings(before, after, moment),
  ];
}
