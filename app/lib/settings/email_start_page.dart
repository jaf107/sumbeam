import 'dart:async';

import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/money_store.dart';
import '../server/email_start.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../setup/busy.dart';
import '../setup/setup_page.dart';
import '../shared/big_button.dart';
import '../shared/day_sheet.dart';
import '../shared/detail_page.dart';
import '../shared/pick_one.dart';
import '../shared/progress_bar.dart';
import '../shared/small_parts.dart';

/// How far back emails are read. Going further back first says how many emails that is and how long it takes.
class EmailStartPage extends StatefulWidget {
  const EmailStartPage(this.start, {super.key});

  final EmailStart start;

  @override
  State<EmailStartPage> createState() => _EmailStartPageState();
}

class _EmailStartPageState extends State<EmailStartPage> with Busy {
  late EmailStart _start = widget.start;

  /// What is tapped but not used yet.
  late StartChoice _choice = _start.choice;
  late DateTime _day = _start.day;

  /// How many older emails the tapped choice adds. Null until Gmail has answered.
  int? _older;
  Timer? _timer;

  Server get _server => ServerScope.of(context);
  bool get _isNew => _choice != _start.choice || (_choice == StartChoice.day && _day != _start.day);

  @override
  void initState() {
    super.initState();
    if (_start.isReading) _lookAgain();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _pick(StartChoice choice, DateTime day) {
    setState(() {
      _choice = choice;
      _day = day;
      _older = null;
      problem = null;
    });
    if (_isNew) unawaited(_count());
  }

  void _pickDay(DateTime today) => showDays(
    context,
    today: today,
    first: DateTime.utc(today.year - 3, today.month, today.day),
    chosen: _choice == StartChoice.day ? _day : _start.day,
    onChoose: (day) => _pick(StartChoice.day, day),
  );

  Future<void> _count() async {
    final (choice, day) = (_choice, _day);
    int? older;
    String? why;
    try {
      older = await _server.olderEmails(choice, day);
    } on ServerProblem catch (error) {
      why = error.message;
    }
    // Something else may be tapped by now.
    if (!mounted || choice != _choice || day != _day) return;
    setState(() {
      _older = older;
      problem = why;
    });
  }

  void _use() => ask(() async {
    final store = MoneyScope.read(context);
    final server = _server;
    final start = await server.readEmailsFrom(_choice, _day);
    if (start.isReading) {
      unawaited(server.catchUp());
    } else {
      store.say('Saved');
    }
    if (!mounted) return;
    _show(start);
    if (start.isReading) _lookAgain();
  });

  void _show(EmailStart start) => setState(() {
    _start = start;
    _choice = start.choice;
    _day = start.day;
    _older = null;
  });

  /// The server reads on by itself. This only shows how far it is.
  void _lookAgain() => _timer = Timer(const Duration(seconds: 4), () async {
    final server = _server;
    try {
      final start = await server.emailStart();
      if (!mounted) return;
      if (start != null) _show(start);
    } on ServerProblem {
      // Without internet, what was there stays.
    }
    if (!mounted) return;
    if (_start.isReading) return _lookAgain();
    // The server may have finished without this phone, so what it found isn't here yet.
    unawaited(server.catchUp());
  });

  @override
  Widget build(BuildContext context) {
    final today = MoneyScope.of(context).now.today;
    final quiet = Look.of(context).quietInk;
    return DetailPage(
      title: 'Read emails from',
      subtitle: 'Going further back never adds the same payment twice.',
      children: [
        for (final (choice, name) in const [
          (StartChoice.month, 'This month'),
          (StartChoice.quarter, 'The last 90 days'),
          (StartChoice.year, 'The last year'),
        ])
          _row(choice, name, startDay(choice.from(today)!, today), () => _pick(choice, choice.from(today)!)),
        _row(
          StartChoice.day,
          'A date you pick',
          _choice == StartChoice.day ? startDay(_day, today) : 'Up to 3 years back',
          () => _pickDay(today),
        ),
        if (_start.isReading)
          _reading(quiet)
        else if (_isNew)
          ..._decide(today, quiet)
        else if (_start.total > 0)
          _done(),
        if (problem case final problem?) ProblemLine(problem),
        ListCard(
          children: [
            const CardHeading('Emails older than 90 days'),
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Paragraph(
                'Sumbeam keeps the entry but not the email’s text. You can still open the email in Gmail.',
                color: quiet,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _row(StartChoice choice, String name, String detail, VoidCallback onTap) => PickOne(
    name: name,
    detail: detail,
    isChosen: _choice == choice,
    // One reading at a time.
    onTap: _start.isReading || isBusy ? null : onTap,
  );

  Widget _reading(Color quiet) {
    final read = _start.total - _start.left;
    return ListCard(
      children: [
        const CardHeading('Reading older emails'),
        ProgressBar((read / _start.total).clamp(0, 1)),
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Paragraph(
            '$read of ${_start.total}. About ${readingTime(_start.left)} left. '
            'You can leave Sumbeam, it carries on.',
            color: quiet,
          ),
        ),
      ],
    );
  }

  List<Widget> _decide(DateTime today, Color quiet) {
    final older = _older;
    if (older == null) {
      return [if (problem == null) Paragraph('Counting the emails in your Gmail…', color: quiet)];
    }
    final emails = older == 1 ? '1 older email' : '$older older emails';
    return [
      Paragraph(
        older > 0
            ? 'About $emails, so roughly ${readingTime(older)}. Gmail limits how fast they can be read.'
            : _day.isAfter(_start.day)
            ? 'New emails count from ${startDay(_day, today)}. Entries you already have stay.'
            : 'Those emails are already read, so nothing changes.',
        color: quiet,
      ),
      BigButton(older > 0 ? 'Read $emails' : 'Use this date', onTap: isBusy ? null : _use),
    ];
  }

  Widget _done() => ListCard(
    children: [
      const CardHeading('Done'),
      ListRow(
        icon: AppIcon.check,
        name: _start.added == 1 ? '1 older entry added' : '${_start.added} older entries added',
        detail: switch (_start.waiting) {
          0 => '',
          1 => '1 question about them waits in Inbox',
          final waiting => '$waiting questions about them wait in Inbox',
        },
        hasLine: false,
      ),
      const ListRow(
        icon: AppIcon.check,
        name: 'Nothing was added twice',
        detail: 'Payments you already had were matched',
      ),
    ],
  );
}
