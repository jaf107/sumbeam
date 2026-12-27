import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/days.dart';
import 'choice_sheet.dart';
import 'tap_area.dart';

/// Slides up a calendar. Days after [today] can't be picked, because an entry has already happened, and
/// neither can days before [first].
Future<void> showDays(
  BuildContext context, {
  required DateTime today,
  DateTime? first,
  required DateTime chosen,
  required ValueChanged<DateTime> onChoose,
}) => showSheet(
  context,
  title: 'Which day?',
  content: (sheet) => _Calendar(
    today: today,
    first: first,
    chosen: chosen,
    onChoose: (day) {
      Navigator.pop(sheet);
      onChoose(day);
    },
  ),
);

class _Calendar extends StatefulWidget {
  const _Calendar({required this.today, required this.first, required this.chosen, required this.onChoose});

  final DateTime today;
  final DateTime? first;
  final DateTime chosen;
  final ValueChanged<DateTime> onChoose;

  @override
  State<_Calendar> createState() => _CalendarState();
}

class _CalendarState extends State<_Calendar> {
  late DateTime _month = widget.chosen.firstOfMonth;

  void _move(int months) => setState(() => _month = DateTime.utc(_month.year, _month.month + months));

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final first = widget.first;
    final isFirst = first != null && !_month.isAfter(first.firstOfMonth);
    final isLast = !_month.isBefore(widget.today.firstOfMonth);
    // The week starts on Sunday, as calendars in Bangladesh do.
    final emptyBefore = _month.weekday % 7;
    final days = [
      for (var i = 0; i < emptyBefore; i++) null,
      for (var date = 1; date <= _month.lastOfMonth.day; date++) DateTime.utc(_month.year, _month.month, date),
    ];
    // Always six weeks, so the sheet doesn't jump between months.
    days.addAll(List.filled(42 - days.length, null));
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: Column(
        children: [
          Row(
            children: [
              if (isFirst) const SizedBox(width: 44) else _arrow(look, AppIcon.left, 'Earlier month', () => _move(-1)),
              Expanded(child: Words('${_month.monthName} ${_month.year}', heavy: true, align: TextAlign.center)),
              if (isLast) const SizedBox(width: 44) else _arrow(look, AppIcon.right, 'Later month', () => _move(1)),
            ],
          ),
          ExcludeSemantics(
            child: Row(
              children: [
                for (final name in const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'])
                  Expanded(
                    child: Words(name, size: WordSize.small, color: look.quietInk, align: TextAlign.center),
                  ),
              ],
            ),
          ),
          for (var week = 0; week < 6; week++)
            Row(children: [for (final day in days.skip(week * 7).take(7)) Expanded(child: _day(look, day))]),
        ],
      ),
    );
  }

  Widget _arrow(Look look, AppIcon icon, String label, VoidCallback onTap) => TapArea(
    onTap: onTap,
    label: label,
    child: SizedBox.square(
      dimension: 44,
      child: Center(child: LineIcon(icon, size: 20, color: look.ink, thickness: 2)),
    ),
  );

  Widget _day(Look look, DateTime? day) {
    if (day == null) return const SizedBox(height: 46);
    final isChosen = day == widget.chosen;
    final isOutside = day.isAfter(widget.today) || day.isBefore(widget.first ?? day);
    final words = Container(
      height: 44,
      margin: const EdgeInsets.all(1),
      alignment: Alignment.center,
      decoration: isChosen ? look.box(look.main.color) : null,
      child: Words(
        '${day.day}',
        heavy: isChosen || day == widget.today,
        color: isChosen
            ? look.main.text
            : isOutside
            ? look.axis
            : look.ink,
      ),
    );
    if (isOutside) return ExcludeSemantics(child: words);
    return TapArea(onTap: () => widget.onChoose(day), label: day.longName, isChosen: isChosen, child: words);
  }
}
