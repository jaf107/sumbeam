import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/account.dart';
import '../money/money_store.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../shared/big_button.dart';
import '../shared/choice_sheet.dart';
import '../shared/tap_area.dart';
import '../shared/text_box.dart';

/// The password of a card's PDF bills (CC18), kept on this phone only. With [isSaved], from "Bill password", it can be
/// forgotten too.
void askBillPassword(BuildContext context, Account card, {bool isSaved = false}) => showSheet(
  context,
  title: '${card.name} bill password',
  content: (sheet) => _PasswordBox(card: card, isSaved: isSaved, sheet: sheet),
);

class _PasswordBox extends StatefulWidget {
  const _PasswordBox({required this.card, required this.isSaved, required this.sheet});

  final Account card;
  final bool isSaved;
  final BuildContext sheet;

  @override
  State<_PasswordBox> createState() => _PasswordBoxState();
}

class _PasswordBoxState extends State<_PasswordBox> {
  final _password = TextEditingController();
  var _isHidden = true;
  var _didntOpen = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    final (server, store) = (ServerScope.of(context), MoneyScope.read(context));
    final opened = await server.openBills(widget.card.key, _password.text);
    if (!mounted) return;
    if (!opened) return setState(() => _didntOpen = true);
    if (widget.sheet.mounted) Navigator.pop(widget.sheet);
    try {
      store.show(await server.loadMoney());
    } on ServerProblem {
      // It shows the next time Sumbeam catches up.
    }
    store.say(widget.isSaved ? 'Password changed' : 'Bill opened');
  }

  Future<void> _forget() async {
    final (server, store) = (ServerScope.of(context), MoneyScope.read(context));
    await server.forgetBillPassword(widget.card.key);
    if (widget.sheet.mounted) Navigator.pop(widget.sheet);
    store.say('Password forgotten');
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextBox(
          controller: _password,
          label: 'Password',
          hint: 'Password',
          isSecret: _isHidden,
          startsOpen: true,
          onChanged: () => setState(() => _didntOpen = false),
          onDone: _open,
          after: TapArea(
            onTap: () => setState(() => _isHidden = !_isHidden),
            label: _isHidden ? 'Show password' : 'Hide password',
            child: SizedBox.square(
              dimension: 46,
              child: Center(child: LineIcon(AppIcon.eye, size: 20, color: look.quietInk)),
            ),
          ),
        ),
        // One line for both, so nothing moves when it didn't open.
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Words(
            _didntOpen ? '⚠ That didn’t open it' : 'Kept on this phone only.',
            size: WordSize.small,
            color: look.quietInk,
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            BigButton(widget.isSaved ? 'Change' : 'Open the bill', onTap: _open),
            if (widget.isSaved) BigButton('Forget', isMain: false, isDestructive: true, onTap: _forget),
            BigButton('Cancel', isMain: false, onTap: () => Navigator.pop(widget.sheet)),
          ],
        ),
      ],
    );
  }
}
