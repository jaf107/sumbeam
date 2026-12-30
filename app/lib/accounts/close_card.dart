import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../money/account.dart';
import '../money/changes.dart';
import '../money/days.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/big_button.dart';
import '../shared/choice_sheet.dart';
import '../shared/day_sheet.dart';
import '../shared/small_parts.dart';

/// Asks on which day the card was closed (CC23). Its entries keep counting, and it stays in "You owe" until ৳0.
void askToClose(BuildContext context, Account card) {
  final store = MoneyScope.read(context);
  final today = store.now.today;
  final owed = card.amount ?? 0;
  var day = today;
  showSheet(
    context,
    title: 'Close ${card.name}?',
    text: owed > 0
        ? 'You still owe ${showTaka(owed)}.'
        : owed < 0
        ? '${showTaka(-owed)} extra on it.'
        : null,
    content: (sheet) => StatefulBuilder(
      builder: (context, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          ListRow(
            icon: AppIcon.calendar,
            name: 'Closed on',
            amount: day.longName,
            hasLine: false,
            hasArrow: true,
            onTap: () => showDays(context, today: today, chosen: day, onChoose: (d) => setState(() => day = d)),
          ),
          BigButton(
            'Close it',
            isDestructive: true,
            onTap: () {
              Navigator.pop(sheet);
              store.change(store.now.withClosed(card.name, day), notice: '${card.name} closed');
            },
          ),
          BigButton('Cancel', isMain: false, onTap: () => Navigator.pop(sheet)),
        ],
      ),
    ),
  );
}

/// Only the person opens a closed card again.
void openAgain(BuildContext context, Account card) {
  final store = MoneyScope.read(context);
  store.change(store.now.withClosed(card.name, null), notice: '${card.name} open again');
}
