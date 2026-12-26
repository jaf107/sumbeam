import 'package:flutter/widgets.dart';

import '../activity/activity_days.dart';
import '../look/icons.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/ask_words.dart';
import '../shared/bottom_bar.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';

/// Every category, with what this month went to it.
class CategoriesPage extends StatelessWidget {
  const CategoriesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final spent = <String, int>{};
    for (final entry in money.entries) {
      if (entry.kind != EntryKind.spent || entry.day.isBefore(money.today.firstOfMonth)) continue;
      spent[entry.category] = (spent[entry.category] ?? 0) + entry.amount;
    }
    return DetailPage(
      title: 'Categories',
      children: [
        ListCard(
          children: [
            for (final (i, name) in money.categories.indexed)
              ListRow(
                icon: iconForCategory(name),
                name: name,
                detail: spent.containsKey(name) ? 'This month' : 'Nothing this month',
                amount: spent.containsKey(name) ? showTaka(spent[name]!) : '',
                hasLine: i > 0,
                onTap: spent.containsKey(name)
                    ? () => TabScope.of(context).goTo(AppTab.activity, activity: ActivityChoice(search: name))
                    : null,
              ),
            ListRow(
              icon: AppIcon.plus,
              name: 'Add a category',
              hasArrow: true,
              onTap: () => _add(context, money.categories),
            ),
          ],
        ),
      ],
    );
  }

  void _add(BuildContext context, List<String> taken) => openFullPage(
    context,
    AskWords(
      title: 'New category',
      help: 'Use it for anything the others don’t fit.',
      hint: 'For example, Pets',
      saveName: 'Add',
      taken: taken,
      onSave: (name) {
        final store = MoneyScope.read(context);
        final settings = store.now.settings;
        store.change(
          store.now.copyWith(settings: settings.copyWith(ownCategories: [...settings.ownCategories, name])),
          notice: '$name added',
        );
      },
    ),
  );
}
