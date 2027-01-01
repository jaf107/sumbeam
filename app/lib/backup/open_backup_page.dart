import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/service_logo.dart';
import '../money/days.dart';
import '../money/money_store.dart';
import '../money/source.dart';
import '../money/taka.dart';
import '../recovery/locked_key.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../setup/busy.dart';
import '../setup/setup_page.dart';
import '../shared/big_button.dart';
import '../shared/room.dart';
import '../shared/small_parts.dart';
import '../shared/text_box.dart';
import 'backup_file.dart';

/// Opens a picked backup file: its password, what is in it, and then everything is back (P12).
class OpenBackupPage extends StatefulWidget {
  const OpenBackupPage({
    super.key,
    required this.locked,
    required this.onBack,
    required this.onBroughtBack,
    required this.onDone,
  });

  final LockedKey locked;
  final VoidCallback onBack;

  /// Called once this device keeps everything. The last page is still to come.
  final VoidCallback onBroughtBack;
  final VoidCallback onDone;

  @override
  State<OpenBackupPage> createState() => _OpenBackupPageState();
}

class _OpenBackupPageState extends State<OpenBackupPage> with Busy {
  final _password = TextEditingController();
  Backup? _backup;
  var _isBack = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _open() => ask(() async {
    // On the web the password holds the page still for some seconds, so the button must say so first.
    await WidgetsBinding.instance.endOfFrame;
    final backup = await openBackup(widget.locked, _password.text);
    if (!mounted) return;
    if (backup == null) {
      problem = 'That password doesn’t open this file';
    } else {
      _backup = backup;
    }
  });

  void _bringBack() {
    final (server, store) = (ServerScope.of(context), MoneyScope.read(context));
    ask(() async {
      await server.bringBack(_backup!.contents);
      store.show(await server.loadMoney());
      if (!mounted) return;
      _isBack = true;
      widget.onBroughtBack();
    });
  }

  void _connectGmail() {
    final (server, store) = (ServerScope.of(context), MoneyScope.read(context));
    ask(() async {
      final answer = await server.connectGmail();
      if (!mounted) return;
      if (answer == GmailAnswer.refused) {
        problem = 'Gmail isn’t connected. Google didn’t get your permission.';
        return;
      }
      store.show(await server.loadMoney());
      widget.onDone();
      store.say('Gmail is connected');
    });
  }

  @override
  Widget build(BuildContext context) {
    final backup = _backup;
    return PopScope(
      // Android's back button goes one step back, like the button on the page.
      canPop: backup == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || isBusy) return;
        _isBack ? widget.onDone() : _backToPassword();
      },
      child: _isBack
          ? _everythingIsBack()
          : backup != null
          ? _whatIsInIt(backup)
          : _typePassword(),
    );
  }

  void _backToPassword() => setState(() {
    _backup = null;
    problem = null;
  });

  Widget _typePassword() => SetupPage(
    onBack: widget.onBack,
    icon: AppIcon.lock,
    title: 'Type its password',
    text: 'The one you chose when you saved it.',
    problem: problem,
    mayFail: true,
    buttons: [BigButton(isBusy ? 'Opening the file…' : 'Open the file', onTap: isBusy ? null : _open)],
    children: [
      TextBox(
        controller: _password,
        label: 'Password',
        hint: 'Password',
        isSecret: true,
        onChanged: () {
          if (problem != null) setState(() => problem = null);
        },
        onDone: _open,
      ),
    ],
  );

  // `digits` groups whole taka, so a count goes in as poisha.
  static String _count(int count, String one, String many) => '${digits(count * 100)} ${count == 1 ? one : many}';

  Widget _whatIsInIt(Backup backup) => SetupPage(
    onBack: isBusy ? null : _backToPassword,
    icon: AppIcon.download,
    title: 'Backup of ${backup.day.longName}',
    text: 'Anything you did after that day isn’t in it.',
    problem: problem,
    mayFail: true,
    buttons: [BigButton(isBusy ? 'Bringing it back…' : 'Bring it back', onTap: isBusy ? null : _bringBack)],
    children: [
      ListCard(
        children: [
          FactRow(
            _count(backup.entries, 'entry', 'entries'),
            backup.from == null ? '' : 'From ${backup.from!.longName} to ${backup.to!.longName}',
            icon: AppIcon.list,
          ),
          FactRow(
            _count(backup.accounts, 'account', 'accounts'),
            'With your Inbox answers and categories',
            icon: AppIcon.bank,
          ),
        ],
      ),
    ],
  );

  Widget _everythingIsBack() => SetupPage(
    icon: AppIcon.check,
    title: 'Everything is back',
    text: 'It is locked on this ${RoomScope.deviceName(context)} now.',
    problem: problem,
    mayFail: mayConnectGmail,
    buttons: [
      // The Android app can't connect Gmail yet, so nothing asks for it there (P28).
      if (mayConnectGmail) ...[
        BigButton('Connect Gmail', onTap: isBusy ? null : _connectGmail),
        BigButton('Not now', isMain: false, onTap: isBusy ? null : widget.onDone),
      ] else
        BigButton('Open Sumbeam', onTap: widget.onDone),
    ],
    children: [
      if (mayConnectGmail)
        const ListCard(
          children: [
            FactRow('Gmail needs connecting again', 'Newer bank emails come in after that', logo: ServiceLogo.gmail),
          ],
        ),
    ],
  );
}
