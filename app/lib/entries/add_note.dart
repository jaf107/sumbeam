import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import '../shared/text_box.dart';
import '../shared/typing_page.dart';

class AddNote extends StatefulWidget {
  const AddNote({super.key, required this.note, required this.onSave});

  final String note;
  final ValueChanged<String> onSave;

  @override
  State<AddNote> createState() => _AddNoteState();
}

class _AddNoteState extends State<AddNote> {
  late final _note = TextEditingController(text: widget.note);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TypingPage(
    saveName: 'Save',
    onSave: () {
      Navigator.pop(context);
      widget.onSave(_note.text.trim());
    },
    children: [
      Semantics(header: true, child: const Words('Note', size: WordSize.title, heavy: true)),
      Paragraph('Only you can see it.', color: Look.of(context).quietInk),
      TextBox(controller: _note, label: 'Note', hint: 'What was this for?', startsOpen: true, onChanged: () {}),
    ],
  );
}
