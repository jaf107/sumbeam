import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import '../server/email_start.dart';
import '../shared/big_button.dart';
import '../shared/pick_one.dart';
import 'setup_page.dart';

/// How far back the first reading goes. An exact date can be picked later, in Settings.
class EmailStartStep extends StatefulWidget {
  const EmailStartStep({
    super.key,
    required this.today,
    required this.chosen,
    required this.onUse,
    required this.onBack,
  });

  final DateTime today;
  final StartChoice chosen;
  final ValueChanged<StartChoice> onUse;
  final VoidCallback onBack;

  @override
  State<EmailStartStep> createState() => _EmailStartStepState();
}

class _EmailStartStepState extends State<EmailStartStep> {
  late StartChoice _chosen = widget.chosen;

  @override
  Widget build(BuildContext context) => SetupPage(
    onBack: widget.onBack,
    title: 'Read emails from',
    text: 'Older emails take longer, because Gmail limits how fast they can be read.',
    buttons: [BigButton('Use this', onTap: () => widget.onUse(_chosen))],
    children: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          for (final (choice, name) in const [
            (StartChoice.month, 'This month'),
            (StartChoice.quarter, 'The last 90 days'),
            (StartChoice.year, 'The last year'),
          ])
            PickOne(
              name: name,
              detail: 'From ${startDay(choice.from(widget.today)!, widget.today)}',
              isChosen: choice == _chosen,
              onTap: () => setState(() => _chosen = choice),
            ),
        ],
      ),
      Paragraph('You can go further back later, or pick an exact date, in Settings.', color: Look.of(context).quietInk),
    ],
  );
}
