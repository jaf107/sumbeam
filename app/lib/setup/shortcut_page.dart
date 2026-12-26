import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/account.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../shared/big_button.dart';
import '../shared/link_button.dart';
import '../shared/small_parts.dart';
import 'busy.dart';
import 'setup_page.dart';

/// How to let Apple's Shortcuts app send money SMS to Sumbeam, because no app may read SMS on an iPhone.
class ShortcutPage extends StatefulWidget {
  const ShortcutPage({
    super.key,
    this.part = 3,
    this.onBack,
    required this.onReady,
    required this.onPaste,
    required this.onLater,
  });

  final int? part;
  final VoidCallback? onBack;
  final VoidCallback onReady;
  final VoidCallback onPaste;
  final VoidCallback onLater;

  @override
  State<ShortcutPage> createState() => _ShortcutPageState();
}

class _ShortcutPageState extends State<ShortcutPage> with Busy {
  void _copyKey() => ask(() async {
    final key = await ServerScope.of(context).newSmsKey();
    await Clipboard.setData(ClipboardData(text: key));
    if (mounted) widget.onReady();
  });

  @override
  Widget build(BuildContext context) => SetupPage(
    part: widget.part,
    onBack: widget.onBack,
    title: 'Pass your money SMS to Sumbeam',
    text: 'A web app can’t read SMS, so Apple’s Shortcuts app sends them. It takes about 2 minutes, once.',
    problem: problem,
    buttons: [
      BigButton('Copy my key and get the shortcut', onTap: isBusy ? null : _copyKey),
      BigButton('Paste SMS myself instead', isMain: false, onTap: widget.onPaste),
      LinkButton('Do this later', onTap: widget.onLater),
    ],
    children: [
      const ListCard(
        children: [
          FactRow('Add our shortcut and paste your key', 'The button below copies the key for you.', number: 1),
          FactRow('In Automation, add one for Message', 'Under Message Contains, type Tk.', number: 2),
          FactRow('Choose Run Immediately', 'Otherwise your iPhone asks you every time.', number: 3),
          FactRow('Pick Send to Sumbeam', 'Then tap Done and come back here.', number: 4),
        ],
      ),
      Paragraph(
        'Every SMS with Tk in it goes to our server in India. Login codes and anything that isn’t a transaction are '
        'thrown away there. The key can only add messages. It can’t open your account.',
        color: Look.of(context).quietInk,
      ),
    ],
  );
}

class WaitForSmsPage extends StatefulWidget {
  const WaitForSmsPage({
    super.key,
    this.part = 3,
    required this.onArrived,
    required this.onLater,
    required this.onNothing,
  });

  final int? part;
  final ValueChanged<Account> onArrived;
  final VoidCallback onLater;
  final VoidCallback onNothing;

  @override
  State<WaitForSmsPage> createState() => _WaitForSmsPageState();
}

class _WaitForSmsPageState extends State<WaitForSmsPage> {
  @override
  void initState() {
    super.initState();
    _wait();
  }

  Future<void> _wait() async {
    try {
      final account = await ServerScope.of(context).firstSms();
      if (mounted && account != null) widget.onArrived(account);
    } on ServerProblem {
      // The page already offers "Nothing arrived", which is the right next step here too.
    }
  }

  @override
  Widget build(BuildContext context) => SetupPage(
    part: widget.part,
    icon: AppIcon.clock,
    title: 'Waiting for your next SMS',
    text:
        'Make any bKash payment, or wait for the next one. It shows up here when it arrives. Older SMS can’t be read '
        'on an iPhone, so bKash starts from today.',
    buttons: [
      BigButton('Check it later', onTap: widget.onLater),
      BigButton('Nothing arrived', isMain: false, onTap: widget.onNothing),
    ],
  );
}

class NoSmsPage extends StatelessWidget {
  const NoSmsPage({super.key, this.part = 3, required this.onOpen, required this.onPaste, required this.onLater});

  final int? part;
  final VoidCallback onOpen;
  final VoidCallback onPaste;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) => SetupPage(
    part: part,
    title: 'Let’s find what’s missing',
    text: 'These are the usual reasons.',
    buttons: [
      BigButton('I’ve fixed it, wait again', onTap: onOpen),
      BigButton('Paste a bKash SMS instead', isMain: false, onTap: onPaste),
      LinkButton('Do this later', onTap: onLater),
    ],
    children: const [
      ListCard(
        children: [
          FactRow('The automation asks first', 'Open it in Shortcuts and choose Run Immediately.', number: 1),
          FactRow(
            'The word is different',
            'It should be Tk, with nothing after it. If your bKash SMS are in Bangla, add a second one with টাকা.',
            number: 2,
          ),
          FactRow('The action is missing', 'The last step should say Send to Sumbeam, with your key in it.', number: 3),
        ],
      ),
    ],
  );
}
