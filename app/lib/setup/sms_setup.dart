import 'package:flutter/widgets.dart';

import '../money/account.dart';
import 'paste_page.dart';
import 'shortcut_page.dart';

enum _SmsStep { shortcut, waiting, nothingCame, paste }

/// Everything about getting SMS in. The setup uses it, and so does Settings.
class SmsSetup extends StatefulWidget {
  const SmsSetup({
    super.key,
    required this.canPassSms,
    this.part,
    required this.onBack,
    required this.onDone,
    required this.onLater,
  });

  /// Only an iPhone has the Shortcuts app. Anywhere else, pasting is the way.
  final bool canPassSms;

  /// Which part of the setup this is. Null in Settings.
  final int? part;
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

  void _go(_SmsStep step) => setState(() => _step = step);

  @override
  Widget build(BuildContext context) => switch (_step) {
    _SmsStep.shortcut => ShortcutPage(
      part: widget.part,
      onBack: widget.onBack,
      onReady: () => _go(_SmsStep.waiting),
      onPaste: () => _go(_SmsStep.paste),
      onLater: widget.onLater,
    ),
    _SmsStep.waiting => WaitForSmsPage(
      part: widget.part,
      onArrived: widget.onDone,
      onLater: widget.onLater,
      onNothing: () => _go(_SmsStep.nothingCame),
    ),
    _SmsStep.nothingCame => NoSmsPage(
      part: widget.part,
      onOpen: () => _go(_SmsStep.waiting),
      onPaste: () => _go(_SmsStep.paste),
      onLater: widget.onLater,
    ),
    _SmsStep.paste => PastePage(onBack: () => _step == _first ? widget.onBack() : _go(_first), onRead: widget.onDone),
  };
}
