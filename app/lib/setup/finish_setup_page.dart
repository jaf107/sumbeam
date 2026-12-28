import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../money/setup_left.dart';
import '../money/source.dart';
import '../settings/halal_page.dart';
import '../settings/settings.dart';
import '../settings/source_page.dart';
import '../shared/big_button.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import 'pick_categories_page.dart';
import 'starting_amounts_page.dart';

/// Everything a person does once, in any order and whenever they like.
class FinishSetupPage extends StatelessWidget {
  const FinishSetupPage({super.key});

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final left = money.setupLeft;
    final toCheck = money.accountsToCheck.length;
    final usesSms = money.sourceOf(SourceKind.sms).isWorking;
    return DetailPage(
      title: left.isEmpty ? 'You’re all set' : 'Finish setting up',
      subtitle: left.isEmpty
          ? 'Inbox now shows only entries that need you.'
          : 'You do these once. Your totals are right when they’re done.',
      children: [
        for (final task in left)
          ListCard(
            children: [
              switch (task) {
                SetupTask.amounts => _row(
                  context,
                  AppIcon.bank,
                  'Check $toCheck ${toCheck == 1 ? 'account' : 'accounts'}',
                  'Type what’s in each, or say it isn’t yours',
                  const StartingAmountsPage(),
                ),
                SetupTask.categories => _row(
                  context,
                  AppIcon.tag,
                  'Pick categories',
                  '${money.unsortedShops.length} shops have none yet',
                  const PickCategoriesPage(),
                ),
                SetupTask.sms => _row(
                  context,
                  AppIcon.message,
                  'Set up bKash SMS',
                  'New payments don’t arrive yet',
                  const SourcePage(SourceKind.sms),
                ),
                SetupTask.interest => _row(
                  context,
                  AppIcon.scale,
                  'Choose Halal or Regular',
                  'Interest counts as income for now',
                  const HalalPage(),
                ),
              },
            ],
          ),
        if (left.length < SetupTask.values.length)
          ListCard(
            children: [
              const CardHeading('Done'),
              if (!left.contains(SetupTask.amounts))
                const ListRow(icon: AppIcon.check, name: 'Starting amounts', detail: 'Every account has one'),
              if (!left.contains(SetupTask.categories))
                const ListRow(icon: AppIcon.check, name: 'Categories', detail: 'Picked for your shops'),
              if (!left.contains(SetupTask.sms))
                ListRow(icon: AppIcon.check, name: 'bKash SMS', detail: usesSms ? 'Working' : 'Not used'),
              if (money.settings.interestIs case final chosen?)
                ListRow(
                  icon: AppIcon.check,
                  name: 'Halal or Regular',
                  detail: chosen == InterestIs.givenAway ? 'Halal' : 'Regular',
                ),
            ],
          ),
        if (left.isEmpty) BigButton('Done', onTap: () => Navigator.pop(context)),
      ],
    );
  }

  Widget _row(BuildContext context, AppIcon icon, String name, String detail, Widget page) => ListRow(
    icon: icon,
    name: name,
    detail: detail,
    hasLine: false,
    hasArrow: true,
    onTap: () => openPage(context, page),
  );
}

/// "4 things left", or "1 thing left".
String thingsLeft(int count) => '$count ${count == 1 ? 'thing' : 'things'} left';
