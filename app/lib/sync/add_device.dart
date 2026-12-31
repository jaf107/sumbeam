import 'package:flutter/widgets.dart';

import '../lock/kept_on_phone.dart';
import '../lock/lock.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/money_store.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../setup/setup_page.dart';
import '../shared/choice_sheet.dart';
import 'hand_over.dart';

const _openedName = 'add-device-opened';

/// Called when "Add a device" opens on this phone.
void markAddingDevice(KeptOnPhone kept) => kept.write(_openedName, '${DateTime.now().millisecondsSinceEpoch}');

/// Whether "Add a device" was opened here in the last 10 minutes. A link from someone else then can't start a hand-over
/// out of nowhere.
bool isAddingDevice(KeptOnPhone kept, {DateTime? now}) {
  final opened = int.tryParse(kept.read(_openedName) ?? '');
  if (opened == null) return false;
  final ago = (now ?? DateTime.now()).millisecondsSinceEpoch - opened;
  return ago >= 0 && ago < const Duration(minutes: 10).inMilliseconds;
}

/// Asks before the data key goes to the device whose QR code this phone's camera scanned. Anyone can send such a link,
/// so it is taken only soon after "Add a device" was opened, and the person checks the code that the new device shows.
void askToAddDevice(BuildContext context, AddRequest request) {
  if (!isAddingDevice(LockScope.of(context).kept)) {
    return MoneyScope.read(context).say('Open “Add a device” first, then scan again');
  }
  _ask(context, request);
}

void _ask(BuildContext context, AddRequest request) => showQuestion(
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

/// "Add a device" on the web: three steps that point to the app, which scans the QR code (P16).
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
        // A phone's camera would open the link in a browser tab that can't see the home-screen web app, so the app
        // scans it instead.
        (2, 'In the Sumbeam phone or Mac app, open “Add a device” and scan its QR code'),
        (3, 'Say yes if the codes match'),
      ])
        _Step(number, step),
      Paragraph('No app? Choose “No other device?” on the new device', color: Look.of(context).quietInk),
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
        Expanded(child: Paragraph(words)),
      ],
    );
  }
}
