import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import '../shared/choice_sheet.dart';

/// Undo is ⌘Z on a Mac, iPad or iPhone, and Ctrl+Z elsewhere. Both work everywhere.
String get undoKey =>
    defaultTargetPlatform == TargetPlatform.macOS || defaultTargetPlatform == TargetPlatform.iOS ? '⌘Z' : 'Ctrl+Z';

/// The keys a question beside the Inbox listens to, on a computer.
Future<void> showInboxKeys(BuildContext context) => showSheet(
  context,
  title: 'Keys in the Inbox',
  content: (sheet) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (keys, does) in [
        ('1 – 9', 'Give that answer'),
        ('↓  ↑', 'Next or earlier question'),
        ('L', 'Later'),
        (undoKey, 'Undo the last answer'),
        ('?', 'Show these keys'),
        ('Esc', 'Close this'),
      ])
        _KeyRow(keys, does),
    ],
  ),
);

class _KeyRow extends StatelessWidget {
  const _KeyRow(this.keys, this.does);

  final String keys;
  final String does;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(
          spacing: 14,
          children: [
            Container(
              constraints: const BoxConstraints(minWidth: 72),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: look.line, width: 1.5),
              ),
              child: Words(keys, heavy: true),
            ),
            Expanded(child: Words(does)),
          ],
        ),
      ),
    );
  }
}
