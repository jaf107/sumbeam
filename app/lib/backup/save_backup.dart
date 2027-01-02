import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../lock/lock.dart';
import '../look/icons.dart';
import '../money/money_store.dart';
import '../recovery/locked_key.dart';
import '../server/server_scope.dart';
import '../settings/save_file.dart';
import '../setup/busy.dart';
import '../setup/setup_page.dart';
import '../shared/big_button.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import '../shared/text_box.dart';
import 'backup_file.dart';
import 'last_backup.dart';

/// Asks for a password, and then where to save the file.
void openSaveBackup(BuildContext context) =>
    openFullPage(context, Builder(builder: (page) => SaveBackupPage(onClose: () => Navigator.of(page).pop())));

/// "Choose a password", for a new backup file (P12).
class SaveBackupPage extends StatefulWidget {
  const SaveBackupPage({super.key, required this.onClose, this.memory = passcodeMemory});

  final VoidCallback onClose;

  /// Fewer only in tests.
  final int memory;

  @override
  State<SaveBackupPage> createState() => _SaveBackupPageState();
}

class _SaveBackupPageState extends State<SaveBackupPage> with Busy {
  final _password = TextEditingController();
  final _again = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  void _save() {
    final password = _password.text;
    final wrong = password.length < 8
        ? 'Use at least 8 letters or digits'
        : password != _again.text
        ? 'The two don’t match'
        : null;
    if (wrong != null) return setState(() => problem = wrong);
    final (server, store, kept) = (ServerScope.of(context), MoneyScope.read(context), LockScope.of(context).kept);
    ask(() async {
      // On the web the password holds the page still for some seconds, so the button must say so first.
      await WidgetsBinding.instance.endOfFrame;
      final backup = Backup.of(store.now, await server.backUp());
      final text = await lockBackup(backup, password, memory: widget.memory);
      try {
        // False when the person closed the phone's save page. Then this page stays, with what was typed.
        if (!await saveFile(backup.fileName, text)) return;
      } on PlatformException {
        if (mounted) problem = 'The backup wasn’t saved. Try again.';
        return;
      }
      markBackup(kept, store.now.today);
      if (mounted) widget.onClose();
      store.say('Backup saved');
    });
  }

  void _typed() {
    if (problem != null) setState(() => problem = null);
  }

  @override
  Widget build(BuildContext context) => SetupPage(
    onBack: widget.onClose,
    icon: AppIcon.lock,
    title: 'Choose a password',
    text: 'At least 8 letters or digits.',
    problem: problem,
    mayFail: true,
    buttons: [BigButton(isBusy ? 'Locking the file…' : 'Save the file', onTap: isBusy ? null : _save)],
    children: [
      TextBox(controller: _password, label: 'Password', hint: 'Password', isSecret: true, onChanged: _typed),
      TextBox(controller: _again, label: 'Once more', hint: 'Once more', isSecret: true, onChanged: _typed),
      const ListCard(
        children: [
          FactRow(
            'Nobody can reset it',
            'Forget it, and the file never opens. Not even for Sumbeam.',
            icon: AppIcon.lock,
          ),
        ],
      ),
    ],
  );
}
