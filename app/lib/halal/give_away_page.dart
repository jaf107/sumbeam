import 'package:flutter/widgets.dart';

import '../activity/activity_days.dart';
import '../entries/ask.dart';
import '../entries/entry_page.dart';
import '../look/icons.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/halal.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/big_button.dart';
import '../shared/bottom_bar.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';

/// Interest that isn't the person's income: how much is left, where it came from and what was given.
class GiveAwayPage extends StatelessWidget {
  const GiveAwayPage({super.key});

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final left = money.leftToGive;
    return DetailPage(
      title: 'Interest to give away',
      amount: showTaka(left),
      subtitle: !money.isHalal
          ? 'Halal is off, so interest counts as income.'
          : left > 0
          ? 'It’s still in your accounts, so your total matches the bank. It isn’t counted as income.'
          : money.givenAway.isNotEmpty
          ? 'All given away.'
          : 'None so far.',
      children: [
        if (left > 0) ...[
          BigButton('I gave it away', onTap: () => askWhereGivenFrom(context)),
          ListCard(
            children: [
              ListRow(
                icon: AppIcon.search,
                name: 'Already in Activity?',
                detail: 'Open that payment and mark it there',
                hasLine: false,
                hasArrow: true,
                onTap: () =>
                    TabScope.of(context).goTo(AppTab.activity, activity: const ActivityChoice(kind: EntryKind.spent)),
              ),
            ],
          ),
        ],
        if (money.keptApart.isNotEmpty)
          ListCard(
            children: [
              const CardHeading('Where it came from'),
              for (final entry in money.keptApart)
                ListRow(
                  icon: AppIcon.bank,
                  name: entry.account,
                  detail: 'Interest, ${entry.day.longName}',
                  amount: showTaka(entry.amount),
                  onTap: () => openPage(context, EntryPage(entry.id)),
                ),
            ],
          ),
        if (money.givenAway.isNotEmpty)
          ListCard(
            children: [
              const CardHeading('Given away'),
              for (final entry in money.givenAway)
                ListRow(
                  icon: AppIcon.gift,
                  name: entry.day == money.today ? 'Today' : entry.day.longName,
                  detail: 'From ${entry.account}',
                  amount: showTaka(entry.amount),
                  onTap: () => openPage(context, EntryPage(entry.id)),
                ),
            ],
          ),
      ],
    );
  }
}

/// Saves that everything left was given away today.
void askWhereGivenFrom(BuildContext context) {
  final store = MoneyScope.read(context);
  final left = showTaka(store.now.leftToGive);
  askAccount(
    context,
    title: 'Where did you give it from?',
    text: '$left. It won’t count as spending.',
    withCards: false,
    onChoose: (account) => store.change(store.now.withInterestGiven(from: account), notice: '$left marked as given'),
  );
}
