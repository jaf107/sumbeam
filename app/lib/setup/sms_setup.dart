import 'package:flutter/widgets.dart';

import '../money/account.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import 'paste_page.dart';
import 'shortcut_page.dart';

enum _SmsStep { shortcut, waiting, nothingCame, paste }

/// Everything about getting SMS in. The setup uses it, and so does Settings.
class SmsSetup extends StatefulWidget {
  const SmsSetup({
    super.key,
    required this.canPassSms,
    required this.gmailWorks,
    required this.onConnectGmail,
    required this.onBack,
    required this.onDone,
    required this.onLater,
  });

  /// Only an iPhone has the Shortcuts app. Anywhere else, pasting is the way.
  final bool canPassSms;

  final bool gmailWorks;
  final VoidCallback onConnectGmail;

  final VoidCallback onBack;

  /// Gets the account of the first SMS.
  final ValueChanged<Account> onDone;
  final VoidCallback onLater;

  @override
  State<SmsSetup> createState() => _SmsSetupState();
}

class _SmsSetupState extends State<SmsSetup> {
  late final _SmsStep _first = widget.canPassSms ? _SmsStep.shortcut : _SmsStep.paste;
  late _SmsStep _step = _first;

  /// Null until the server says, because the warning about it may not appear once the page is open.
  bool? _hadOldShortcut;

  @override
  void initState() {
    super.initState();
    if (widget.canPassSms) _askAboutOldShortcut();
  }

  Future<void> _askAboutOldShortcut() async {
    var had = false;
    try {
      had = await ServerScope.of(context).hadOldShortcut();
    } on ServerProblem {
      // Without internet, the page is still worth showing.
    }
    if (mounted) setState(() => _hadOldShortcut = had);
  }

  void _go(_SmsStep step) => setState(() => _step = step);

  @override
  Widget build(BuildContext context) {
    final hadOldShortcut = _hadOldShortcut;
    if (widget.canPassSms && hadOldShortcut == null) return const SizedBox();
    SmsByEmailPage page({required bool isWaiting}) => SmsByEmailPage(
      onBack: widget.onBack,
      gmailWorks: widget.gmailWorks,
      hadOldShortcut: hadOldShortcut ?? false,
      isWaiting: isWaiting,
      onConnectGmail: widget.onConnectGmail,
      onDone: widget.onDone,
      onNothing: () => _go(_SmsStep.nothingCame),
      onPaste: () => _go(_SmsStep.paste),
      onLater: widget.onLater,
    );
    return switch (_step) {
      _SmsStep.shortcut => page(isWaiting: false),
      _SmsStep.waiting => page(isWaiting: true),
      _SmsStep.nothingCame => NoSmsPage(
        onOpen: () => _go(_SmsStep.waiting),
        onPaste: () => _go(_SmsStep.paste),
        onLater: widget.onLater,
      ),
      _SmsStep.paste => PastePage(onBack: () => _step == _first ? widget.onBack() : _go(_first), onRead: widget.onDone),
    };
  }
}
