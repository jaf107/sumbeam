import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../money/money_store.dart';
import 'entries_file.dart';
import 'save_file.dart';

Future<void> downloadEntries(BuildContext context) async {
  final store = MoneyScope.read(context);
  try {
    if (await saveFile('sumbeam-entries.csv', entriesFile(store.now))) store.say('Your entries are saved');
  } on PlatformException {
    store.say('Your entries weren’t saved. Try again.');
  }
}
