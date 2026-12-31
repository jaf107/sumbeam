import 'package:flutter/widgets.dart';

import '../activity/activity_days.dart';
import '../entries/ask.dart';
import '../look/icons.dart';
import '../money/categories.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/halal.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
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
    for (final entry in money.counted) {
      if (entry.kind != EntryKind.spent || entry.day.isBefore(money.today.firstOfMonth)) continue;
      for (final (category, share) in entry.shares) {
        spent[category] = (spent[category] ?? 0) + share;
      }
    }
    return DetailPage(
      title: 'Categories',
      children: [
        ListCard(
          children: [
            const CardHeading('Spent this month'),
            for (final name in money.categories)
              ListRow(
                icon: money.iconOf(name),
                name: name,
                detail: categoryHelp[name] ?? '',
                amount: spent.containsKey(name) ? showTaka(spent[name]!) : '',
                onTap: spent.containsKey(name)
                    ? () => TabScope.of(context).goTo(AppTab.activity, activity: ActivityChoice(search: name))
                    : null,
              ),
            ListRow(
              icon: AppIcon.plus,
              name: 'Add a category',
              hasArrow: true,
              onTap: () => addCategory(context, onAdded: (_) {}),
            ),
          ],
        ),
      ],
    );
  }
}
