import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../loading/rows.dart' show dhakaClock;
import '../look/icons.dart';
import '../look/look.dart';
import '../look/service_logo.dart';
import '../look/words.dart';
import '../money/account.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../shared/account_icon.dart';
import '../shared/big_button.dart';
import '../shared/link_button.dart';
import '../shared/same_height.dart';
import '../shared/small_parts.dart';
import '../shared/tap_area.dart';
import 'setup_page.dart';

/// No app may read SMS on an iPhone, so an automation in Apple's Shortcuts app emails each bank SMS to the person's own
/// Gmail, and Sumbeam reads it with the other emails (P22). `reader/lib/src/forwarded_sms.dart` reads that email.
///
/// One page for every state, so nothing moves: before, waiting, and once an SMS arrived.
class SmsByEmailPage extends StatefulWidget {
  const SmsByEmailPage({
    super.key,
    this.onBack,
    required this.gmailWorks,
    required this.hadOldShortcut,
    this.isWaiting = false,
    required this.onConnectGmail,
    required this.onDone,
    required this.onNothing,
    required this.onPaste,
    required this.onLater,
  });

  final VoidCallback? onBack;

  /// The SMS come as emails, so without Gmail there is nothing to read them from.
  final bool gmailWorks;

  /// Whether the old Shortcut ever sent an SMS to our server. While it runs too, each SMS comes twice.
  final bool hadOldShortcut;

  /// Starts waiting at once, such as after "I've fixed it, wait again".
  final bool isWaiting;

  final VoidCallback onConnectGmail;

  /// Gets the account of the SMS that arrived.
  final ValueChanged<Account> onDone;
  final VoidCallback onNothing;
  final VoidCallback onPaste;
  final VoidCallback onLater;

  @override
  State<SmsByEmailPage> createState() => _SmsByEmailPageState();
}

enum _Wait { notYet, waiting, arrived }

class _SmsByEmailPageState extends State<SmsByEmailPage> {
  _Wait _wait = _Wait.notYet;

  /// After 3 minutes, "Nothing arrived" is the main button.
  bool _isLong = false;
  Timer? _timer;
  Account? _account;
  String _arrivedAt = '';

  @override
  void initState() {
    super.initState();
    if (widget.isWaiting) _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() => _wait = _Wait.waiting);
    _timer = Timer(const Duration(minutes: 3), () => setState(() => _isLong = true));
    Account? account;
    try {
      account = await ServerScope.of(context).firstSms();
    } on ServerProblem {
      // "Nothing arrived" is the right next step here too.
    }
    if (!mounted) return;
    _timer?.cancel();
    setState(() {
      if (account == null) {
        _isLong = true;
      } else {
        _wait = _Wait.arrived;
        _account = account;
        _arrivedAt = dhakaClock(DateTime.now()) ?? '12:00 am';
      }
    });
  }

  @override
  Widget build(BuildContext context) => SetupPage(
    onBack: widget.onBack,
    icon: AppIcon.mail,
    title: 'Send bank SMS to your Gmail',
    text: 'Your iPhone emails each bank SMS to you. Sumbeam reads it with your other mail.',
    buttons: [
      switch (_wait) {
        _Wait.notYet => BigButton('Done, wait for one', onTap: widget.gmailWorks ? _start : null),
        _Wait.waiting => BigButton('Nothing arrived', isMain: _isLong, onTap: widget.onNothing),
        _Wait.arrived => BigButton('Continue', onTap: () => widget.onDone(_account!)),
      },
      BigButton('Paste SMS instead', isMain: false, onTap: widget.onPaste),
      LinkButton('Later', onTap: widget.onLater),
    ],
    children: [
      SameHeight(
        index: widget.gmailWorks ? 0 : 1,
        children: [
          const _Steps(),
          ListCard(
            children: [
              const FactRow('Connect Gmail first', 'Your SMS come in as emails.', logo: ServiceLogo.gmail),
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: BigButton('Connect Gmail', onTap: widget.onConnectGmail),
              ),
            ],
          ),
        ],
      ),
      // Known before the page opens, so it never appears later.
      if (widget.hadOldShortcut)
        const ProblemLine('Delete the old “Send to Sumbeam” automation, or each SMS comes twice.'),
      SameHeight(
        index: _wait.index,
        children: [
          Paragraph('Then tap Done. Your next bank SMS shows up here.', color: Look.of(context).quietInk),
          const ListCard(
            children: [
              ListRow(
                icon: AppIcon.clock,
                name: 'Waiting for your next bank SMS',
                detail: 'Make a bKash payment, or wait for one',
                hasLine: false,
              ),
            ],
          ),
          ListCard(
            children: [
              ListRow(
                icon: AppIcon.check,
                picture: _account == null ? null : AccountIcon(_account!),
                name: '${_account?.name ?? 'bKash'} SMS arrived, $_arrivedAt',
                amount: _account?.amount == null ? '' : showTaka(_account!.amount!),
                hasLine: false,
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

/// What to set up in the Shortcuts app, in order.
class _Steps extends StatelessWidget {
  const _Steps();

  @override
  Widget build(BuildContext context) => const ListCard(
    children: [
      FactRow('Open Shortcuts, then Automation, then Message.', '', number: 1),
      _CopyRow(FactRow('Message contains: Tk', 'Bangla SMS? Add one more with টাকা.', number: 2), copies: 'Tk'),
      _CopyRow(
        FactRow(
          'Send Email to your Gmail, subject “Sumbeam SMS”.',
          // The lines that forwarded_sms.dart looks for. Sender, Current Date and Content are what Shortcuts calls them.
          'In the body, one per line:\nFrom: Sender\nAt: Current Date, as ISO 8601\nMessage: Content',
          number: 3,
        ),
        copies: 'Sumbeam SMS',
      ),
      FactRow('Choose Run Immediately.', '', number: 4),
    ],
  );
}

/// A step with a Copy button, for words that must be exactly right.
class _CopyRow extends StatelessWidget {
  const _CopyRow(this.row, {required this.copies});

  final FactRow row;
  final String copies;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: row),
      TapArea(
        label: 'Copy $copies',
        onTap: () async {
          final store = MoneyScope.read(context);
          await Clipboard.setData(ClipboardData(text: copies));
          store.say('Copied $copies');
        },
        child: const SizedBox(
          height: 54,
          child: Padding(
            padding: EdgeInsets.only(left: 12),
            child: Center(child: Words('Copy', heavy: true)),
          ),
        ),
      ),
    ],
  );
}

/// Where "Nothing arrived" leads.
class NoSmsPage extends StatelessWidget {
  const NoSmsPage({super.key, required this.onOpen, required this.onPaste, required this.onLater});

  final VoidCallback onOpen;
  final VoidCallback onPaste;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) => SetupPage(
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
          FactRow('The word is different', 'It should be Tk. For Bangla SMS, add one more with টাকা.', number: 2),
          FactRow(
            'The email isn’t sent',
            'Apple Mail needs your Gmail in it, and the subject must be Sumbeam SMS.',
            number: 3,
          ),
        ],
      ),
    ],
  );
}
