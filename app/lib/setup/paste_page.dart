import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import '../money/account.dart';
import '../server/server_scope.dart';
import '../shared/big_button.dart';
import '../shared/text_box.dart';
import 'busy.dart';
import 'setup_page.dart';

/// For when the Shortcut doesn't work, and for Android in a browser, where nothing can pass SMS on.
class PastePage extends StatefulWidget {
  const PastePage({super.key, this.title = 'Paste your latest bKash SMS', required this.onBack, required this.onRead});

  final String title;
  final VoidCallback onBack;

  /// Gets the account the SMS is about.
  final ValueChanged<Account> onRead;

  @override
  State<PastePage> createState() => _PastePageState();
}

class _PastePageState extends State<PastePage> with Busy {
  final _typed = TextEditingController();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  void _read() => ask(() async {
    final account = await ServerScope.of(context).readPasted(_typed.text);
    if (!mounted) return;
    if (account == null) {
      problem = 'Sumbeam found no payment in that. Copy the whole message and try again.';
    } else {
      widget.onRead(account);
    }
  });

  @override
  Widget build(BuildContext context) => SetupPage(
    onBack: widget.onBack,
    title: widget.title,
    text: 'Hold the message in your SMS app, tap Copy, then paste it here.',
    problem: problem,
    mayFail: true,
    buttons: [BigButton('Read it', onTap: isBusy || _typed.text.trim().isEmpty ? null : _read)],
    children: [
      TextBox(
        controller: _typed,
        label: 'Message',
        hint: 'Paste here',
        startsOpen: true,
        lines: 6,
        onChanged: () => setState(() => problem = null),
      ),
      Paragraph('Don’t paste login codes. Sumbeam throws them away if you do.', color: Look.of(context).quietInk),
    ],
  );
}
