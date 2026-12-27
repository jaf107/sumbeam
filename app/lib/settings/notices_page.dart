import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../money/money_store.dart';
import '../shared/choice_sheet.dart';
import '../shared/detail_page.dart';
import '../shared/small_parts.dart';
import '../shared/switch_row.dart';
import 'settings.dart';

/// Which notifications may come.
class NoticesPage extends StatelessWidget {
  const NoticesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = MoneyScope.of(context);
    final settings = store.now.settings;
    void save(Settings changed, {String? notice}) =>
        store.change(store.now.copyWith(settings: changed), notice: notice);
    return DetailPage(
      title: 'Notifications',
      subtitle: 'Amounts stay hidden on your lock screen.',
      children: [
        ListCard(
          children: [
            const CardHeading('Needs you'),
            _row(NoticeAbout.questions, settings, save),
            // Also there while it is off, so the switches below stay in place.
            ListRow(
              icon: AppIcon.clock,
              name: 'Ask me at',
              detail: settings.asksAt,
              hasArrow: true,
              onTap: () => showChoices(
                context,
                title: 'When should Sumbeam ask?',
                text: 'One notification for the whole day.',
                choices: [
                  for (final time in const ['9:00 am', '1:00 pm', '6:00 pm', '8:00 pm', '10:00 pm'])
                    SheetChoice(
                      name: time,
                      icon: AppIcon.clock,
                      isChosen: time == settings.asksAt,
                      onTap: () => save(settings.copyWith(asksAt: time), notice: 'Sumbeam will ask at $time'),
                    ),
                ],
              ),
            ),
            for (final about in const [NoticeAbout.cardBill, NoticeAbout.otherBill, NoticeAbout.cardFee])
              _row(about, settings, save),
          ],
        ),
        ListCard(
          children: [
            const CardHeading('Good to know'),
            for (final about in const [NoticeAbout.expectedMoney, NoticeAbout.biggestDay, NoticeAbout.week])
              _row(about, settings, save),
          ],
        ),
      ],
    );
  }

  Widget _row(NoticeAbout about, Settings settings, ValueChanged<Settings> save) {
    final (icon, name, detail) = switch (about) {
      NoticeAbout.questions => (AppIcon.help, 'Entries to answer', 'Once a day, only if there are any'),
      NoticeAbout.cardBill => (AppIcon.card, 'Card bill', '5 days and 1 day before'),
      NoticeAbout.otherBill => (AppIcon.bill, 'Other bills', 'The day before'),
      NoticeAbout.cardFee => (AppIcon.card, 'Card fee you can avoid', 'When you fall behind, or can ask the bank'),
      NoticeAbout.expectedMoney => (AppIcon.arrived, 'Money you expect', 'When it arrives, or if it’s late'),
      NoticeAbout.biggestDay => (AppIcon.chart, 'Biggest day of the month', 'When a day passes all the others'),
      NoticeAbout.week => (AppIcon.calendar, 'Your week in one line', 'Friday evening'),
    };
    return SwitchRow(
      icon: icon,
      name: name,
      detail: detail,
      isOn: settings.notices.contains(about),
      onChange: (isOn) => save(
        settings.copyWith(
          notices: {
            for (final other in NoticeAbout.values)
              if (other == about ? isOn : settings.notices.contains(other)) other,
          },
        ),
      ),
    );
  }
}
