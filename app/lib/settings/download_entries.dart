import 'package:flutter/widgets.dart';

import '../money/money_store.dart';
import 'entries_file.dart';
import 'save_file.dart';

void downloadEntries(BuildContext context) {
  final store = MoneyScope.read(context);
  final isSaved = saveFile('sumbeam-entries.csv', entriesFile(store.now.entries));
  store.say(isSaved ? 'Your entries are downloaded' : 'This works in the web app for now');
}
