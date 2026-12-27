import 'package:flutter/widgets.dart';

import '../look/tone.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../settings/settings.dart';
import '../shared/ask_name_and_icon.dart';
import '../shared/choice_sheet.dart';
import '../shared/open_page.dart';
import '../shared/pick_sheet.dart';

/// The sheets that ask for one part of an entry. Adding, changing and the Inbox all use them.

void askCategory(
  BuildContext context, {
  String title = 'Category',
  String? text,
  String? chosen,
  Tone tone = Tone.nothing,
  required ValueChanged<String> onChoose,
}) {
  final money = MoneyScope.read(context).now;
  showPicks(
    context,
    title: title,
    text: text,
    tone: tone,
    choices: [
      for (final category in money.categories)
        SheetChoice(
          name: category,
          icon: money.iconOf(category),
          isChosen: category == chosen,
          onTap: () => onChoose(category),
        ),
    ],
    onNew: () => addCategory(context, onAdded: onChoose),
  );
}

/// Adds a category of the person's own.
void addCategory(BuildContext context, {required ValueChanged<String> onAdded}) => _addOwn(
  context,
  title: 'New category',
  help: 'Use it for anything the others don’t fit.',
  hint: 'For example, Pets',
  taken: MoneyScope.read(context).now.categories,
  add: (settings, name) => settings.copyWith(ownCategories: [...settings.ownCategories, name]),
  onAdded: onAdded,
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

/// What kind of money came in, such as a salary.
void askIncomeKind(
  BuildContext context, {
  String? chosen,
  Tone tone = Tone.nothing,
  required ValueChanged<String> onChoose,
}) {
  final money = MoneyScope.read(context).now;
  showPicks(
    context,
    title: 'What kind of money?',
    tone: tone,
    choices: [
      for (final kind in money.incomeKinds)
        SheetChoice(name: kind, icon: money.iconOfKind(kind), isChosen: kind == chosen, onTap: () => onChoose(kind)),
    ],
    onNew: () => _addOwn(
      context,
      title: 'New kind of money',
      help: 'It is in this list from now on.',
      hint: 'For example, Freelance',
      taken: money.incomeKinds,
      add: (settings, name) => settings.copyWith(ownIncomeKinds: [...settings.ownIncomeKinds, name]),
      onAdded: onChoose,
    ),
  );
}

/// Puts a label on an entry, or takes one off. A label says why, such as a trip, whatever the category is.
void askLabel(BuildContext context, String entryId) {
  final store = MoneyScope.read(context);
  void put(List<String> Function(List<String> labels) change, String notice) {
    final entry = store.now.entries.where((e) => e.id == entryId).firstOrNull;
    if (entry != null) store.change(store.now.withLabels(entry, change(entry.labels)), notice: notice);
  }

  final now = store.now.entries.where((e) => e.id == entryId).firstOrNull?.labels ?? const [];
  final own = store.now.settings.ownLabels;
  void open() => _addOwn(
    context,
    title: 'New label',
    help: 'For things that belong together, such as a trip.',
    hint: 'For example, Sylhet trip',
    taken: own,
    add: (settings, name) => settings.copyWith(ownLabels: [...settings.ownLabels, name]),
    onAdded: (name) => put((labels) => [...labels, name], 'Label added'),
  );
  // With nothing to choose from yet, the first one is made right away.
  if (own.isEmpty) return open();
  showPicks(
    context,
    title: 'Label',
    choices: [
      for (final label in own)
        SheetChoice(
          name: label,
          icon: store.now.iconOf(label),
          isChosen: now.contains(label),
          onTap: () => now.contains(label)
              ? put((labels) => [...labels.where((one) => one != label)], 'Label removed')
              : put((labels) => [...labels, label], 'Label added'),
        ),
    ],
    onNew: open,
  );
}

void _addOwn(
  BuildContext context, {
  required String title,
  required String help,
  required String hint,
  required List<String> taken,
  required Settings Function(Settings settings, String name) add,
  required ValueChanged<String> onAdded,
}) => openFullPage(
  context,
  AskNameAndIcon(
    title: title,
    help: help,
    hint: hint,
    taken: taken,
    onSave: (name, icon) {
      final store = MoneyScope.read(context);
      final settings = add(store.now.settings, name);
      store.change(
        store.now.copyWith(settings: settings.copyWith(ownIcons: {...settings.ownIcons, name: icon})),
        notice: '$name added',
      );
      onAdded(name);
    },
  ),
);
