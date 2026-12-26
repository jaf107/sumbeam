import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import '../money/taka.dart';
import 'number_keys.dart';
import 'typing_page.dart';

/// Asks for one amount, with large number keys. A computer's own number keys work too.
class AskAmount extends StatefulWidget {
  const AskAmount({
    super.key,
    required this.title,
    required this.help,
    this.start,
    this.mayBeZero = false,
    this.most,
    required this.onSave,
  });

  final String title;

  /// The line under the amount. It gets what is typed so far, or null.
  final String Function(int? amount) help;
  final int? start;
  final bool mayBeZero;

  /// More than this can't be saved. [help] then says why.
  final int? most;

  /// Called after this page has closed.
  final ValueChanged<int> onSave;

  @override
  State<AskAmount> createState() => _AskAmountState();
}

class _AskAmountState extends State<AskAmount> {
  late int? _amount = widget.start;

  void _save() {
    final amount = _amount!;
    Navigator.pop(context);
    widget.onSave(amount);
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final amount = _amount;
    final canSave = amount != null && (amount > 0 || widget.mayBeZero) && amount <= (widget.most ?? amount);
    return NumberKeyboard(
      start: widget.start,
      onChanged: (amount) => setState(() => _amount = amount),
      builder: (keys) => TypingPage(
        saveName: 'Save',
        onSave: canSave ? _save : null,
        bottom: keys,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(header: true, child: Paragraph(widget.title, color: look.quietInk)),
              Semantics(
                liveRegion: true,
                child: ShrinkToFit(child: Words(showTaka(amount ?? 0), size: WordSize.huge, heavy: true)),
              ),
              Paragraph(widget.help(amount), color: look.quietInk),
            ],
          ),
        ],
      ),
    );
  }
}
