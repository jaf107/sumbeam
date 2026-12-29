import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import '../money/money_store.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../setup/setup_page.dart';
import '../shared/choice_sheet.dart';
import 'hand_over.dart';

/// Asks before the data key goes to the device whose QR code this phone's camera scanned. Anyone can send such a link,
/// so the person checks the code that the new device shows.
void askToAddDevice(BuildContext context, AddRequest request) => showQuestion(
  context,
  title: 'Does it show ${request.code}?',
  text: 'Add it only if it does. It will see all your money.',
  firstIsMain: true,
  answers: [
    ('Yes, add it', () => _add(context, request)),
    ('Not now', () => MoneyScope.read(context).say('Nothing was sent')),
  ],
);

Future<void> _add(BuildContext context, AddRequest request) async {
  final store = MoneyScope.read(context);
  try {
    await ServerScope.of(context).addDevice(request);
    store.say('The ${request.kind} is added');
  } on ServerProblem catch (problem) {
    store.say(problem.message);
  }
}

/// "Add a device": how the person adds one, in three steps.
class AddDevicePage extends StatelessWidget {
  const AddDevicePage({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => SetupPage(
    onBack: onBack,
    title: 'Add a device',
    children: [
      for (final (number, step) in [
        (1, 'Sign in on the new device'),
        (2, 'Scan its QR code with this phone’s camera'),
        (3, 'Say yes if the codes match'),
      ])
        _Step(number, step),
    ],
  );
}

class _Step extends StatelessWidget {
  const _Step(this.number, this.words);

  final int number;
  final String words;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Row(
      spacing: 12,
      children: [
        Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: look.tint, shape: BoxShape.circle),
          child: Words('$number', heavy: true),
        ),
        Expanded(child: Words(words)),
      ],
    );
  }
}
