import 'package:flutter/widgets.dart';

import '../coming_up/coming_up_page.dart';
import '../coming_up/salary_day_page.dart';
import '../look/icons.dart';
import '../money/coming_up.dart';
import '../money/days.dart';
import '../money/investment.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import '../shared/switch_row.dart';
import 'categories_page.dart';
import 'halal_page.dart';
import 'settings.dart';

/// What comes back every month, how entries are sorted, and what Sumbeam asks about.
class YourMoneyPage extends StatelessWidget {
  const YourMoneyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = MoneyScope.of(context);
    final money = store.now;
    final settings = money.settings;
    void save(Settings changed) => store.change(money.copyWith(settings: changed));
    return DetailPage(
      title: 'Your money',
      children: [
        ListCard(
          children: [
            const CardHeading('Every month'),
            _row(
              context,
              AppIcon.calendar,
              'Salary day',
              money.salary?.date == null ? 'Not fixed' : 'Day ${money.salary!.date}',
              const SalaryDayPage(),
            ),
            _row(
              context,
              AppIcon.bill,
              'Monthly bills',
              money.bills.length == 1 ? '1 bill' : '${money.bills.length} bills',
              const ComingUpPage(),
            ),
          ],
        ),
        ListCard(
          children: [
            const CardHeading('How it’s sorted'),
            _row(context, AppIcon.tag, 'Categories', '${money.categories.length} categories', const CategoriesPage()),
            _row(context, AppIcon.scale, 'Halal or Regular', switch (settings.interestIs) {
              InterestIs.givenAway => 'Halal',
              InterestIs.income => 'Regular',
              null => 'Not chosen yet',
            }, const HalalPage()),
          ],
        ),
        ListCard(
          children: [
            const CardHeading('Ask me about'),
            SwitchRow(
              icon: AppIcon.cash,
              name: 'Cash',
              detail: _nextCount(money),
              isOn: settings.asksAboutCash,
              onChange: (isOn) => save(settings.copyWith(asksAboutCash: isOn)),
            ),
            if (money.investments.any((one) => one.kind != InvestmentKind.hasEnd))
              SwitchRow(
                icon: AppIcon.chart,
                name: 'Investment values',
                detail: 'Once a month',
                isOn: settings.asksWorth,
                onChange: (isOn) => save(settings.copyWith(asksWorth: isOn)),
              ),
          ],
        ),
      ],
    );
  }

  Widget _row(BuildContext context, AppIcon icon, String name, String detail, Widget page) =>
      ListRow(icon: icon, name: name, detail: detail, hasArrow: true, onTap: () => openPage(context, page));

  String _nextCount(MyMoney money) {
    final counted = money.accounts.map((a) => a.countedOn).nonNulls.firstOrNull;
    if (!money.settings.asksAboutCash || counted == null) return 'Once a week';
    final next = counted.add(const Duration(days: 7));
    return next.isAfter(money.today) ? 'Once a week, next on ${next.longName}' : 'Once a week, waiting in your Inbox';
  }
}
