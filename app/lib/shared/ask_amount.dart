import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import '../money/taka.dart';
import 'link_button.dart';
import 'number_keys.dart';
import 'typing_page.dart';

/// Asks for one amount, or a plain number, with large number keys. A computer's own number keys work too.
class AskAmount extends StatefulWidget {
  const AskAmount({
    super.key,
    required this.title,
    required this.help,
    this.isMoney = true,
    this.start,
    this.mayBeZero = false,
    this.most,
    this.least,
    this.saveName = 'Save',
    this.onUnsure,
    required this.onSave,
  });

  final String title;

  /// Off for a number of something, such as purchases. Then [start], [help] and [onSave] use plain numbers.
  final bool isMoney;

  /// The line under the amount. It gets what is typed so far, or null.
  final String Function(int? amount) help;
  final int? start;
  final bool mayBeZero;

  /// More than this can't be saved. [help] then says why.
  final int? most;

  /// Less than this can't be saved either.
  final int? least;

  /// "Next" when another question follows.
  final String saveName;

  /// Shows "I'm not sure". Called after this page has closed.
  final VoidCallback? onUnsure;

  /// Called after this page has closed.
  final ValueChanged<int> onSave;

  @override
  State<AskAmount> createState() => _AskAmountState();
}

class _AskAmountState extends State<AskAmount> {
  /// In poisha, or the plain number.
  late int? _amount = widget.start;

  /// The keys count in hundredths, because they are made for money.
  int get _size => widget.isMoney ? 1 : 100;

  void _save() {
    final amount = _amount!;
    Navigator.pop(context);
    widget.onSave(amount);
  }

  void _unsure() {
    Navigator.pop(context);
    widget.onUnsure!();
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final amount = _amount;
    final canSave =
        amount != null &&
        (amount > 0 || widget.mayBeZero) &&
        amount <= (widget.most ?? amount) &&
        amount >= (widget.least ?? amount);
    return NumberKeyboard(
      start: widget.start == null ? null : widget.start! * _size,
      onChanged: (typed) => setState(() => _amount = typed == null ? null : typed ~/ _size),
      onDone: canSave ? _save : null,
      builder: (keys) => TypingPage(
        saveName: widget.saveName,
        onSave: canSave ? _save : null,
        bottom: keys,
        below: widget.onUnsure == null ? null : LinkButton('I’m not sure', onTap: _unsure),
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(header: true, child: Paragraph(widget.title, color: look.quietInk)),
              Semantics(
                liveRegion: true,
                child: ShrinkToFit(
                  child: Words(
                    widget.isMoney ? showTaka(amount ?? 0) : digits((amount ?? 0) * _size),
                    size: WordSize.huge,
                    heavy: true,
                  ),
                ),
              ),
              ConstrainedBox(
                // Room for two lines, so nothing jumps while typing.
                constraints: BoxConstraints(minHeight: MediaQuery.textScalerOf(context).scale(42)),
                child: Paragraph(widget.help(amount), color: look.quietInk),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
