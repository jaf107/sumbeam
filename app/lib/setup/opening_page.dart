import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../money/money_store.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../shared/big_button.dart';
import 'busy.dart';
import 'setup_page.dart';

/// Loads the money of someone who is signed in already.
class OpeningPage extends StatefulWidget {
  const OpeningPage({super.key, required this.isSetUp, required this.onOpen, required this.onSignInEnded});

  /// Whether the person has finished the setup. If not, everything has to come from the server.
  final bool isSetUp;

  /// Gets Google's answer about Gmail, if the person is just back from its page, or how connecting a way to sign in
  /// went.
  final void Function(GmailAnswer? gmail, String? connected) onOpen;
  final ValueChanged<String> onSignInEnded;

  @override
  State<OpeningPage> createState() => _OpeningPageState();
}

class _OpeningPageState extends State<OpeningPage> with Busy {
  @override
  void initState() {
    super.initState();
    _open();
  }

  void _open() => ask(() async {
    final (server, store) = (ServerScope.of(context), MoneyScope.read(context));
    try {
      final connected = await server.finishConnecting();
      final gmail = await server.finishGmail();
      final money = await (widget.isSetUp ? server.open() : server.loadMoney());
      if (!mounted) return;
      store.show(money);
      widget.onOpen(gmail, connected == null ? null : connected.problem ?? '${connected.way.name} is connected');
    } on ServerProblem catch (ended) {
      if (server.isSignedIn || !mounted) rethrow;
      widget.onSignInEnded(ended.message);
    }
  });

  @override
  Widget build(BuildContext context) => SetupPage(
    icon: AppIcon.clock,
    title: problem == null ? 'Opening Sumbeam' : 'Sumbeam can’t open yet',
    text: problem == null ? 'Getting your entries.' : 'Your entries are safe on our server.',
    problem: problem,
    buttons: [if (problem != null) BigButton('Try again', onTap: isBusy ? null : _open)],
  );
}
