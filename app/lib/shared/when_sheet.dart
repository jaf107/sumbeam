import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/days.dart';
import '../money/expected.dart';
import 'big_button.dart';
import 'choice_sheet.dart';
import 'tap_area.dart';

/// Asks when money should come: first the month, then the day. "Not sure" gives null.
Future<void> askWhen(
  BuildContext context, {
  required DateTime today,
  int monthsAway = 0,
  required ValueChanged<When?> onChoose,
}) {
  final months = [for (var i = 0; i < 12; i++) DateTime.utc(today.year, today.month + monthsAway + i)];
  return showChoices(
    context,
    title: 'When should it come?',
    text: 'A rough month is fine.',
    choices: [
      for (final month in months)
        SheetChoice(
          name: month.year == today.year || monthsAway == 0 ? month.monthName : '${month.monthName} ${month.year}',
          icon: AppIcon.calendar,
          onTap: () => _askDayIn(context, month, today: today, onChoose: onChoose),
        ),
      SheetChoice(
        name: 'Later',
        icon: AppIcon.clock,
        onTap: () => askWhen(context, today: today, monthsAway: monthsAway + 12, onChoose: onChoose),
      ),
      SheetChoice(name: 'Not sure', icon: AppIcon.help, onTap: () => onChoose(null)),
    ],
  );
}

void _askDayIn(BuildContext context, DateTime month, {required DateTime today, required ValueChanged<When?> onChoose}) {
  final name = month.monthName;
  showSheet(
    context,
    title: 'Which day in $name?',
    content: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        _DateGrid(
          count: month.lastOfMonth.day,
          canPick: (date) => DateTime.utc(month.year, month.month, date).isAfter(today),
          labelFor: (date) => '$date $name',
          onPick: (date) {
            Navigator.pop(sheet);
            onChoose(When(DateTime.utc(month.year, month.month, date)));
          },
        ),
        BigButton(
          'Any time in $name',
          isMain: false,
          onTap: () {
            Navigator.pop(sheet);
            onChoose(When(month.lastOfMonth, isRough: true));
          },
        ),
      ],
    ),
  );
}

/// Asks for this month or one of the eleven before it, such as the month of a statement.
Future<void> askPastMonth(
  BuildContext context, {
  required String title,
  String? text,
  required DateTime today,
  required ValueChanged<DateTime> onChoose,
}) => showChoices(
  context,
  title: title,
  text: text,
  choices: [
    for (var i = 0; i < 12; i++)
      if (DateTime.utc(today.year, today.month - i) case final month)
        SheetChoice(
          name: month.year == today.year ? month.monthName : '${month.monthName} ${month.year}',
          icon: AppIcon.calendar,
          onTap: () => onChoose(month),
        ),
  ],
);

/// Asks for a day that comes every month, from 1 to 31.
Future<void> askDateOfMonth(
  BuildContext context, {
  String title = 'Which day of the month?',
  String? text,
  int? chosen,
  required ValueChanged<int> onChoose,
}) => showSheet(
  context,
  title: title,
  text: text,
  content: (sheet) => _DateGrid(
    count: 31,
    chosen: chosen,
    labelFor: (date) => 'Day $date',
    onPick: (date) {
      Navigator.pop(sheet);
      onChoose(date);
    },
  ),
);

/// Numbers in rows of seven, like a calendar without weekdays.
class _DateGrid extends StatelessWidget {
  const _DateGrid({required this.count, this.chosen, this.canPick, required this.labelFor, required this.onPick});

  final int count;
  final int? chosen;
  final bool Function(int date)? canPick;
  final String Function(int date) labelFor;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: Column(
        children: [
          for (var first = 1; first <= count; first += 7)
            Row(
              children: [
                for (var date = first; date < first + 7; date++)
                  Expanded(child: date > count ? const SizedBox() : _date(look, date)),
              ],
            ),
        ],
      ),
    );
  }

  Widget _date(Look look, int date) {
    final isChosen = date == chosen;
    final isOff = !(canPick?.call(date) ?? true);
    final words = Container(
      height: 44,
      margin: const EdgeInsets.all(1),
      alignment: Alignment.center,
      decoration: isChosen ? look.box(look.main.color) : null,
      child: Words(
        '$date',
        heavy: isChosen,
        color: isChosen
            ? look.main.text
            : isOff
            ? look.axis
            : look.ink,
      ),
    );
    if (isOff) return ExcludeSemantics(child: words);
    return TapArea(onTap: () => onPick(date), label: labelFor(date), isChosen: isChosen, child: words);
  }
}
