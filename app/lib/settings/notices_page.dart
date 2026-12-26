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
            for (final about in NoticeAbout.values) ...[
              _row(about, settings, save),
              if (about == NoticeAbout.questions && settings.notices.contains(about))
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
            ],
          ],
        ),
      ],
    );
  }

  Widget _row(NoticeAbout about, Settings settings, ValueChanged<Settings> save) {
    final (icon, name, detail) = switch (about) {
      NoticeAbout.questions => (
        AppIcon.help,
        'Entries need your answer',
        'Once a day at ${settings.asksAt}, only if there are any',
      ),
      NoticeAbout.expectedMoney => (AppIcon.arrived, 'Money you expect', 'When it arrives, or if it’s late'),
      NoticeAbout.cardBill => (
        AppIcon.card,
        'A card bill you haven’t paid',
        '5 days before it’s due, and again 1 day before',
      ),
      NoticeAbout.otherBill => (AppIcon.bill, 'Another bill is due tomorrow', 'Only if it isn’t paid yet'),
      NoticeAbout.cardFee => (AppIcon.card, 'A card fee you can avoid', 'Falling behind, or time to ask the bank'),
      NoticeAbout.biggestDay => (AppIcon.chart, 'Your biggest day this month', 'When a day passes all the others'),
      NoticeAbout.week => (AppIcon.calendar, 'Your week in one line', 'Friday evening'),
    };
    return SwitchRow(
      icon: icon,
      name: name,
      detail: detail,
      isOn: settings.notices.contains(about),
      hasLine: about != NoticeAbout.values.first,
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
