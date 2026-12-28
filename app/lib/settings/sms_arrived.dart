import 'package:flutter/widgets.dart';

import '../money/account.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../setup/paste_page.dart';
import '../shared/open_page.dart';

/// Lets the person add an SMS that didn't arrive by itself.
void pasteSms(BuildContext context) => openFullPage(
  context,
  Builder(
    builder: (page) => PastePage(
      title: 'Paste an SMS',
      onBack: () => Navigator.pop(page),
      onRead: (account) => smsArrived(page, account, 'Read. It’s in ${account.name}'),
    ),
  ),
);

/// Closes the page on which an SMS came in, and counts SMS as working.
void smsArrived(BuildContext page, Account account, String notice) {
  final store = MoneyScope.read(page);
  Navigator.pop(page);
  store.change(store.now.withSmsFrom(account));
  store.say(notice);
}
