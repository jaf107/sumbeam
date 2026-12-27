import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../setup/setup_page.dart';
import '../shared/number_keys.dart';
import 'passcode_so_far.dart';

/// Asks for six digits twice.
class ChoosePasscode extends StatefulWidget {
  const ChoosePasscode({super.key, this.part = 3, required this.onBack, required this.onChosen});

  final int? part;
  final VoidCallback onBack;
  final Future<void> Function(String passcode) onChosen;

  @override
  State<ChoosePasscode> createState() => _ChoosePasscodeState();
}

class _ChoosePasscodeState extends State<ChoosePasscode> {
  PasscodeSoFar _soFar = const PasscodeSoFar();

  Future<void> _onDigit(String digit) async {
    if (_soFar.isDone) return;
    setState(() => _soFar = _soFar.plus(digit));
    if (!_soFar.isFull) return;
    if (_soFar.isDone) return widget.onChosen(_soFar.typed);
    // The sixth mark stays in sight for a moment before the page moves on.
    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (mounted && _soFar.isFull) setState(() => _soFar = _soFar.next);
  }

  void _onErase() => setState(() => _soFar = _soFar.erased);

  @override
  Widget build(BuildContext context) {
    final isSecond = _soFar.first != null;
    return ComputerKeys(
      onDigit: _onDigit,
      onErase: _onErase,
      child: SetupPage(
        part: widget.part,
        onBack: widget.onBack,
        title: isSecond ? 'Enter it once more' : 'Choose a passcode',
        text: isSecond ? 'So you know you typed it right' : 'Six digits, different from your card PINs',
        problem: _soFar.problem,
        mayFail: true,
        hasNumberKeys: true,
        buttons: [NumberPad(onDigit: _onDigit, onErase: _onErase)],
        children: [PasscodeMarks(_soFar.typed.length)],
      ),
    );
  }
}

/// Six marks that fill up while a passcode is typed. The digits themselves never show.
class PasscodeMarks extends StatelessWidget {
  const PasscodeMarks(this.typed, {super.key});

  final int typed;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Semantics(
      label: '$typed of ${PasscodeSoFar.length} digits typed',
      child: Row(
        spacing: 10,
        children: [
          for (var i = 0; i < PasscodeSoFar.length; i++)
            Container(
              width: 34,
              height: 12,
              decoration: BoxDecoration(
                color: i < typed ? look.main.color : look.line,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
        ],
      ),
    );
  }
}
