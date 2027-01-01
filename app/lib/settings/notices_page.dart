import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../money/money_store.dart';
import '../shared/choice_sheet.dart';
import '../shared/detail_page.dart';
import '../shared/small_parts.dart';
import '../shared/switch_row.dart';
import 'settings.dart';

/// The four switches, each with what it turns on. Bills are card bills and other bills together.
const reminderSwitches = [
  (AppIcon.bill, 'Bills, 1 day before', 'Card bills 5 days too', {NoticeAbout.cardBill, NoticeAbout.otherBill}),
  (AppIcon.arrived, 'Money that is late', 'Salary, payouts', {NoticeAbout.expectedMoney}),
  (AppIcon.help, 'Inbox once a day', 'How many questions wait', {NoticeAbout.questions}),
  (AppIcon.bank, 'A bank goes quiet', 'When its messages stop', {NoticeAbout.bankQuiet}),
];

/// How many of the four switches are on.
int remindersOn(Settings settings) => reminderSwitches.where((s) => s.$4.any(settings.notices.contains)).length;

/// Which reminders this phone makes (notify/). Drawn and approved on 29 December 2026; bills row words on 1 January 2027.
class NoticesPage extends StatelessWidget {
  const NoticesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = MoneyScope.of(context);
    final settings = store.now.settings;
    void save(Settings changed, {String? notice}) =>
        store.change(store.now.copyWith(settings: changed), notice: notice);
    return DetailPage(
      title: 'Reminders',
      // The browser can't show them while Sumbeam is closed, so the web app only keeps the switches.
      subtitle: kIsWeb
          ? 'Reminders work in the phone and Mac apps.'
          : 'Made on this phone. Our server never sees them.',
      children: [
        ListCard(
          children: [
            for (final (icon, name, detail, notices) in reminderSwitches) ...[
              SwitchRow(
                icon: icon,
                name: name,
                detail: detail,
                isOn: notices.any(settings.notices.contains),
                onChange: (isOn) => save(
                  settings.copyWith(
                    notices: isOn ? {...settings.notices, ...notices} : settings.notices.difference(notices),
                  ),
                ),
              ),
              // Also there while the Inbox is off, so the switch below stays in place.
              if (notices.contains(NoticeAbout.questions))
                ListRow(
                  icon: AppIcon.clock,
                  name: 'At',
                  detail: settings.asksAt,
                  hasArrow: true,
                  onTap: () => showChoices(
                    context,
                    title: 'When should Sumbeam remind you?',
                    text: 'One reminder for the whole day.',
                    choices: [
                      for (final time in const ['9:00 am', '1:00 pm', '6:00 pm', '8:00 pm', '9:00 pm', '10:00 pm'])
                        SheetChoice(
                          name: time,
                          icon: AppIcon.clock,
                          isChosen: time == settings.asksAt,
                          onTap: () =>
                              save(settings.copyWith(asksAt: time), notice: 'Sumbeam will remind you at $time'),
                        ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ],
    );
  }
}
