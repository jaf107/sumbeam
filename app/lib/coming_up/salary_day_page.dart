import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../money/coming_up.dart';
import '../money/days.dart';
import '../money/expected.dart';
import '../money/found_monthly.dart';
import '../money/money_store.dart';
import '../money/monthly.dart';
import '../money/plan_changes.dart';
import '../money/taka.dart';
import '../shared/big_button.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import '../shared/when_sheet.dart';
import 'found_bills_page.dart';

/// Asks which day the salary comes, and shows what it found in past entries.
class SalaryDayPage extends StatelessWidget {
  const SalaryDayPage({super.key, this.isFirstTime = false});

  /// Coming from Home's "Add your salary day and bills". The bills are asked next.
  final bool isFirstTime;

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final payments = money.foundSalary;
    return DetailPage(
      title: 'When does your salary come?',
      subtitle: 'It then shows under Coming up on Home.',
      children: [
        if (payments != null)
          ListCard(
            children: [
              ListRow(
                icon: AppIcon.plus,
                name: '${showTaka(payments.first.amount)} reached ${payments.first.account}',
                detail: payments.reversed.map((p) => p.day.longName).join(' and '),
                hasLine: false,
              ),
            ],
          ),
        if (payments != null)
          ButtonPair(
            BigButton(
              'Yes, the ${ordinal(payments.first.day.day)}',
              onTap: () => _save(context, payments.first.day.day),
            ),
            BigButton('Another day', isMain: false, onTap: () => _askDay(context)),
          )
        else
          BigButton('Choose the day', onTap: () => _askDay(context)),
        ListCard(
          children: [
            ListRow(
              icon: AppIcon.skip,
              name: 'It isn’t the same every month',
              detail: 'Leave it out of Coming up',
              hasLine: false,
              hasArrow: true,
              onTap: () => _notFixed(context),
            ),
          ],
        ),
      ],
    );
  }

  void _askDay(BuildContext context) => askDateOfMonth(
    context,
    chosen: MoneyScope.read(context).now.salary?.date,
    onChoose: (date) => _save(context, date),
  );

  void _save(BuildContext context, int date) {
    final store = MoneyScope.read(context);
    final money = store.now;
    final old = money.salary;
    final payments = money.foundSalary;
    // One that came already this month is next due next month.
    final cameOn = payments?.first.day;
    final after = cameOn?.firstOfMonth == money.today.firstOfMonth ? money.today.lastOfMonth : money.today.plusDays(-1);
    final salary = Expected(
      name: Expected.salary,
      amount: old?.amount ?? payments?.first.amount,
      when: When(nextMonthly(date, after: after)),
      everyMonth: true,
      date: date,
      into: old?.into ?? payments?.first.account ?? money.mainAccount,
    );
    store.change(money.withSalary(salary), notice: 'Salary day is the ${ordinal(date)}');
    _next(context);
  }

  void _notFixed(BuildContext context) {
    final store = MoneyScope.read(context);
    store.change(store.now.withSalary(null), notice: 'Salary is left out of Coming up');
    _next(context);
  }

  void _next(BuildContext context) {
    final hasBills = MoneyScope.read(context).now.foundBills.isNotEmpty;
    Navigator.pop(context);
    if (isFirstTime && hasBills) openPage(context, const FoundBillsPage());
  }
}
