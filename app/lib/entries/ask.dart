import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../money/entry.dart';
import '../money/money_store.dart';
import '../shared/choice_sheet.dart';

/// The sheets that ask for one part of an entry. Adding, changing and the Inbox all use them.

void askCategory(
  BuildContext context, {
  String title = 'Category',
  String? text,
  String? chosen,
  required ValueChanged<String> onChoose,
}) => showChoices(
  context,
  title: title,
  text: text,
  choices: [
    for (final category in MoneyScope.read(context).now.categories)
      SheetChoice(
        name: category,
        icon: iconForCategory(category),
        isChosen: category == chosen,
        onTap: () => onChoose(category),
      ),
  ],
);

void askAccount(
  BuildContext context, {
  String title = 'Which account?',
  String? text,
  String? chosen,
  String? except,
  bool withCards = true,
  required ValueChanged<String> onChoose,
}) => showChoices(
  context,
  title: title,
  text: text,
  choices: [
    for (final account in MoneyScope.read(context).now.accounts)
      if (account.name != except && (withCards || !account.isCard))
        SheetChoice(
          name: account.name,
          icon: account.kind.icon,
          account: account,
          isChosen: account.name == chosen,
          onTap: () => onChoose(account.name),
        ),
  ],
);

const _incomeKinds = [
  ('Salary', AppIcon.arrived),
  ('From a friend', AppIcon.people),
  ('Gift', AppIcon.gift),
  ('Refund', AppIcon.back),
  ('Interest', AppIcon.chart),
  ('Other', AppIcon.other),
];

void askIncomeKind(BuildContext context, {String? chosen, required ValueChanged<String> onChoose}) => showChoices(
  context,
  title: 'What kind of money?',
  choices: [
    for (final (name, icon) in _incomeKinds)
      SheetChoice(name: name, icon: icon, isChosen: name == chosen, onTap: () => onChoose(name)),
  ],
);
