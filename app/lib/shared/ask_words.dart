import 'package:flutter/widgets.dart';

import '../look/words.dart';
import 'text_box.dart';
import 'same_height.dart';
import 'typing_page.dart';

/// Asks for one line of words, such as a note or a new name.
class AskWords extends StatefulWidget {
  const AskWords({
    super.key,
    required this.title,
    required this.help,
    required this.hint,
    this.start = '',
    this.saveName = 'Save',
    this.mayBeEmpty = false,
    this.taken = const [],
    required this.onSave,
  });

  final String title;
  final String help;
  final String hint;
  final String start;
  final String saveName;
  final bool mayBeEmpty;

  /// Names that already exist, so they can't be used again.
  final List<String> taken;

  /// Called after this page has closed.
  final ValueChanged<String> onSave;

  @override
  State<AskWords> createState() => _AskWordsState();
}

class _AskWordsState extends State<AskWords> {
  late final _typed = TextEditingController(text: widget.start);

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  void _save() {
    final words = _typed.text.trim();
    Navigator.pop(context);
    widget.onSave(words);
  }

  @override
  Widget build(BuildContext context) {
    final words = _typed.text.trim();
    final isTaken = widget.taken.any((name) => name.toLowerCase() == words.toLowerCase());
    final canSave = !isTaken && (words.isNotEmpty || widget.mayBeEmpty);
    return TypingPage(
      saveName: widget.saveName,
      onSave: canSave ? _save : null,
      children: [
        Semantics(
          header: true,
          child: ShrinkToFit(child: Words(widget.title, size: WordSize.title, heavy: true)),
        ),
        SteadyText(
          isTaken ? 'You already have this one.' : widget.help,
          others: ['You already have this one.', widget.help],
        ),
        TextBox(
          controller: _typed,
          label: widget.title,
          hint: widget.hint,
          startsOpen: true,
          onChanged: () => setState(() {}),
        ),
      ],
    );
  }
}
