import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import '../money/card_limit.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/segments.dart';
import '../shared/taka_box.dart';
import '../shared/text_box.dart';
import '../shared/typing_page.dart';

/// "Card limit" (CC19): how the limit works, and the limit of each part. The dollar box is always there, faint until
/// "Taka and dollar" is chosen, so nothing moves.
class CardLimitPage extends StatefulWidget {
  const CardLimitPage(this.cardName, {super.key});

  final String cardName;

  @override
  State<CardLimitPage> createState() => _CardLimitPageState();
}

class _CardLimitPageState extends State<CardLimitPage> {
  final _taka = TextEditingController();
  final _dollar = TextEditingController();
  final _dollarFocus = FocusNode();
  final _faint = TextEditingController();
  late CardLimit _was;
  LimitKind? _kind;
  var _isTapped = false;

  @override
  void initState() {
    super.initState();
    _was = MoneyScope.read(context).now.accountCalled(widget.cardName)?.limit ?? CardLimit.none;
    _kind = _was.kind;
    if (_was.taka case final taka?) _taka.text = digits(taka);
    if (_was.dollar case final dollar?) _dollar.text = foreignDigits(dollar);
  }

  @override
  void dispose() {
    _taka.dispose();
    _dollar.dispose();
    _dollarFocus.dispose();
    _faint.dispose();
    super.dispose();
  }

  bool get _hasParts => _kind == LimitKind.parts;
  int? get _typedTaka => typedTaka(_taka);

  /// In cents. Whole dollars are typed, as whole taka are.
  int? get _typedDollar => _hasParts ? typedTaka(_dollar) : null;

  void _choose(LimitKind? kind) => setState(() {
    _kind = kind;
    _isTapped = true;
  });

  void _save() {
    final store = MoneyScope.read(context);
    // A kind the person didn't tap stays the alerts' guess, so the Inbox can still ask.
    final chosen = _isTapped ? _kind : _was.chosenKind;
    final next = _was.withChosen(chosen, _was.isChosen ? null : _was.kind, taka: _typedTaka, dollar: _typedDollar);
    store.change(store.now.withLimit(widget.cardName, next), notice: 'Limit saved');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final hasNumber = (_typedTaka ?? 0) > 0 || (_typedDollar ?? 0) > 0;
    final isChanged = _typedTaka != _was.taka || _typedDollar != _was.dollar || (_isTapped && _kind != _was.kind);
    // An empty box clears that limit, so Save is on for that too. Undo covers a mistake.
    final canSave = isChanged && (hasNumber || _isTapped || _was.taka != null || _was.dollar != null);
    return TypingPage(
      saveName: 'Save',
      onSave: canSave ? _save : null,
      children: [
        Semantics(header: true, child: const Words('Card limit', size: WordSize.title, heavy: true)),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            const Words('How does the limit work?', heavy: true),
            Segments<LimitKind?>(
              current: _kind,
              onChoose: _choose,
              options: const [Segment(LimitKind.one, 'One limit'), Segment(LimitKind.parts, 'Taka and dollar')],
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            const Words('Taka limit', heavy: true),
            TakaBox(controller: _taka, label: 'Taka limit', onChanged: () => setState(() {})),
          ],
        ),
        // A tap on the faint box chooses two parts and puts the cursor in it. While faint it is empty; what was
        // typed comes back if two parts are chosen again.
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _hasParts
              ? null
              : () {
                  _choose(LimitKind.parts);
                  _dollarFocus.requestFocus();
                },
          child: Opacity(
            opacity: _hasParts ? 1 : 0.4,
            child: IgnorePointer(
              ignoring: !_hasParts,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  const Words('Dollar limit', heavy: true),
                  TextBox(
                    controller: _hasParts ? _dollar : _faint,
                    focus: _dollarFocus,
                    label: 'Dollar limit',
                    hint: '0',
                    typing: digitsOnly,
                    formats: const [TakaFormat(foreignDigits)],
                    isRight: true,
                    before: Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Text('\$', style: wordsStyle(context, WordSize.body, heavy: true, color: look.ink)),
                    ),
                    onChanged: () => setState(() {}),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
