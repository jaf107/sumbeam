import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:pdfrx/pdfrx.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../money/days.dart';
import '../money/statement.dart';
import '../server/server_scope.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';

/// One statement: the bank's own PDF, and a way to the lines that differ (CC18). The file stays on this phone.
class StatementPage extends StatefulWidget {
  const StatementPage(this.statement, {super.key});

  final CardStatement statement;

  @override
  State<StatementPage> createState() => _StatementPageState();
}

class _StatementPageState extends State<StatementPage> {
  late final Future<({Uint8List pdf, String? password})?> _file = ServerScope.of(context)
      .statementPdf(widget.statement.id);

  @override
  Widget build(BuildContext context) {
    final s = widget.statement;
    final look = Look.of(context);
    return DetailPage(
      title: '${s.billedOn.monthName} statement',
      children: [
        if (s.toCheck > 0)
          ListCard(
            children: [
              ListRow(
                icon: AppIcon.help,
                name: '${s.toCheck} to check',
                detail: 'Answer them in Inbox',
                needsAnswer: true,
                hasLine: false,
                hasArrow: true,
                onTap: () => openInbox(context),
              ),
            ],
          ),
        // The same height while it loads, so nothing moves when the file arrives.
        SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.7,
          child: DecoratedBox(
            decoration: look.box(look.card),
            child: FutureBuilder(
              future: _file,
              builder: (context, got) => switch (got.data) {
                final file? => PdfViewer.data(file.pdf, sourceName: s.id, passwordProvider: () => file.password),
                null => const SizedBox.shrink(),
              },
            ),
          ),
        ),
      ],
    );
  }
}
