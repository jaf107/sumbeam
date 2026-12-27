import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../money/money_store.dart';
import '../server/email_start.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import 'email_start_page.dart';

/// Says from which day emails are read, and opens the page to change it.
class EmailStartRow extends StatefulWidget {
  const EmailStartRow({super.key});

  @override
  State<EmailStartRow> createState() => _EmailStartRowState();
}

class _EmailStartRowState extends State<EmailStartRow> {
  EmailStart? _start;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Again after every change to the money, because reading older emails changes that.
    MoneyScope.of(context);
    _load();
  }

  Future<EmailStart?> _load() async {
    try {
      final start = await ServerScope.of(context).emailStart();
      if (mounted && start != null) setState(() => _start = start);
    } on ServerProblem {
      // Opening the row says so.
    }
    return _start;
  }

  Future<void> _open() async {
    final store = MoneyScope.read(context);
    final start = await _load();
    if (!mounted) return;
    if (start == null) return store.say(ServerProblem.noInternet.message);
    openPage(context, EmailStartPage(start));
  }

  @override
  Widget build(BuildContext context) => ListRow(
    icon: AppIcon.calendar,
    name: 'Read emails from',
    detail: _start?.words(MoneyScope.of(context).now.today) ?? '',
    hasLine: false,
    hasArrow: true,
    onTap: _open,
  );
}
