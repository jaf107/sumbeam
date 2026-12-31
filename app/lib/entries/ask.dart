import 'package:flutter/widgets.dart';

import '../look/tone.dart';
import '../money/categories.dart';
import '../money/changes.dart';
import '../money/entry.dart';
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
  Set<String> except = const {},
  required ValueChanged<String> onChoose,
}) {
  final money = MoneyScope.read(context).now;
  showPicks(
    context,
    title: title,
    text: text,
    tone: tone,
    choices: [
      for (final category in money.categories.where((c) => !except.contains(c)))
        SheetChoice(
          name: category,
          icon: money.iconOf(category),
          help: categoryHelp[category],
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
  bool onlyCards = false,
  required ValueChanged<String> onChoose,
}) => showChoices(
  context,
  title: title,
  text: text,
  choices: [
    for (final account in MoneyScope.read(context).now.accounts)
      if (account.name != except && (withCards || !account.isCard) && (!onlyCards || account.isCard))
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
        SheetChoice(
          name: kind,
          icon: money.iconOfKind(kind),
          help: incomeKindHelp[kind],
          isChosen: kind == chosen,
          onTap: () => onChoose(kind),
        ),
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

/// Puts a label on entries, or takes one off. A label says why, such as a trip, whatever the category is.
///
/// With several entries, a label that all of them have is taken off all of them, and any other is put on all.
void askLabel(BuildContext context, List<String> entryIds, {VoidCallback? onDone}) {
  final store = MoneyScope.read(context);
  List<Entry> chosen() => [...store.now.entries.where((e) => entryIds.contains(e.id))];
  void put(String label, {required bool isOn}) {
    final entries = chosen();
    if (entries.isEmpty) return;
    final count = entries.length == 1 ? '' : ' on ${entries.length} entries';
    store.change(
      store.now.withLabelFor(entries, label, isOn: isOn),
      notice: isOn ? 'Label added$count' : 'Label removed${count.replaceFirst(' on ', ' from ')}',
    );
    onDone?.call();
  }

  final now = chosen();
  bool hasAll(String label) => now.isNotEmpty && now.every((e) => e.labels.contains(label));
  final own = store.now.settings.ownLabels;
  void open() => _addOwn(
    context,
    title: 'New label',
    help: 'For things that belong together, such as a trip.',
    hint: 'For example, Sylhet trip',
    taken: own,
    add: (settings, name) => settings.copyWith(ownLabels: [...settings.ownLabels, name]),
    onAdded: (name) => put(name, isOn: true),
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
          isChosen: hasAll(label),
          onTap: () => put(label, isOn: !hasAll(label)),
        ),
    ],
    onNew: open,
  );
}

/// Chooses one label, or makes a new one, without putting it on anything yet.
void chooseLabel(BuildContext context, {String? chosen, required ValueChanged<String> onChoose}) {
  final store = MoneyScope.read(context);
  final own = store.now.settings.ownLabels;
  void open() => _addOwn(
    context,
    title: 'New label',
    help: 'For things that belong together, such as a trip.',
    hint: 'For example, Sylhet trip',
    taken: own,
    add: (settings, name) => settings.copyWith(ownLabels: [...settings.ownLabels, name]),
    onAdded: onChoose,
    tells: false,
  );
  if (own.isEmpty) return open();
  showPicks(
    context,
    title: 'Label',
    choices: [
      for (final label in own)
        SheetChoice(
          name: label,
          icon: store.now.iconOf(label),
          isChosen: label == chosen,
          onTap: () => onChoose(label),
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
  bool tells = true,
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
        // Without a notice when the label is only chosen, since it would cover the button that uses it.
        notice: tells ? '$name added' : null,
      );
      onAdded(name);
    },
  ),
);
