import 'dart:async';

import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../money/days.dart';
import '../money/money_store.dart';
import '../server/email_start.dart';
import '../server/server_scope.dart';
import '../setup/busy.dart';
import '../setup/setup_page.dart';
import '../shared/big_button.dart';
import '../shared/day_sheet.dart';
import '../shared/detail_page.dart';
import '../shared/pick_one.dart';
import '../shared/small_parts.dart';

/// Reads a period of emails once more, for ones Sumbeam missed. It never goes before the day emails are read from.
class ReadAgainPage extends StatefulWidget {
  const ReadAgainPage(this.start, {super.key});

  final EmailStart start;

  @override
  State<ReadAgainPage> createState() => _ReadAgainPageState();
}

class _ReadAgainPageState extends State<ReadAgainPage> with Busy {
  /// How many days back. Null for a day the person picked.
  int? _days = 30;
  DateTime? _picked;

  /// Never before the day emails are read from.
  DateTime _notBeforeStart(DateTime day) => day.isBefore(widget.start.day) ? widget.start.day : day;

  DateTime _from(DateTime today) => _notBeforeStart(_picked ?? today.plusDays(-_days!));

  void _pickDay(DateTime today) => showDays(
    context,
    today: today,
    first: widget.start.day,
    chosen: _from(today),
    onChoose: (day) => setState(() {
      _days = null;
      _picked = day;
      problem = null;
    }),
  );

  void _read(DateTime from, DateTime today) => ask(() async {
    final (server, store) = (ServerScope.of(context), MoneyScope.read(context));
    await server.readAgain(from);
    unawaited(server.catchUp());
    store.say('Reading emails from ${startDay(from, today)} again');
    if (mounted) Navigator.of(context).pop();
  });

  @override
  Widget build(BuildContext context) {
    final today = MoneyScope.of(context).now.today;
    return DetailPage(
      title: 'Read a period again',
      children: [
        for (final days in const [7, 30, 90])
          PickOne(
            name: 'The last $days days',
            detail: startDay(_notBeforeStart(today.plusDays(-days)), today),
            isChosen: _days == days,
            onTap: isBusy
                ? null
                : () => setState(() {
                    _days = days;
                    _picked = null;
                    problem = null;
                  }),
          ),
        PickOne(
          name: 'From a day',
          detail: _picked == null ? 'Back to ${startDay(widget.start.day, today)}' : startDay(_picked!, today),
          isChosen: _days == null,
          onTap: isBusy ? null : () => _pickDay(today),
        ),
        const ListCard(
          children: [
            ListRow(icon: AppIcon.check, name: 'Nothing is counted twice', detail: 'Emails you have are skipped'),
            ListRow(icon: AppIcon.check, name: 'What you changed or deleted stays so', detail: ''),
          ],
        ),
        BigButton('Read again', onTap: isBusy ? null : () => _read(_from(today), today)),
        // Under the button, so a problem moves nothing.
        if (problem case final problem?) ProblemLine(problem),
      ],
    );
  }
}
