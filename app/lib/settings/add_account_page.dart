import 'package:flutter/widgets.dart';

import '../lock/lock.dart';
import '../money/money_store.dart';
import '../recovery/way_back_row.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../settings/settings.dart';
import '../setup/busy.dart';
import '../setup/setup_page.dart';
import '../setup/sign_in_pages.dart';
import '../shared/big_button.dart';
import '../shared/open_page.dart';
import '../shared/room.dart';
import '../sync/new_device_page.dart';
import '../sync/sync_row.dart';

void openAddAccount(BuildContext context) => openFullPage(context, AddAccountPage(onAdded: _added(context)));

/// Back in Settings: syncing is the reason to add an account. Someone whose account syncs already adds this device.
Future<void> Function() _added(BuildContext context) => () async {
  final (store, server, kept) = (MoneyScope.read(context), ServerScope.of(context), LockScope.of(context).kept);
  store.say('Account added');
  if (!context.mounted) return;
  if (await server.needsAdding().catchError((_) => false)) {
    if (context.mounted) openNewDevicePage(context);
    return;
  }
  if (!context.mounted) return;
  askToSync(
    context,
    onSync: () async {
      try {
        await sendWayBack(kept, server, starting: true);
        await server.syncAcrossDevices(on: true);
        store.say('Your devices sync from now on');
      } on ServerProblem catch (problem) {
        store.say(problem.message);
      }
    },
  );
};

/// A guest adds an account (P3): the same Google or email as on the first page. Everything on this device stays. An
/// email that has an account already opens it, and this device's entries join it.
class AddAccountPage extends StatefulWidget {
  const AddAccountPage({super.key, required this.onAdded});

  final Future<void> Function() onAdded;

  @override
  State<AddAccountPage> createState() => _AddAccountPageState();
}

class _AddAccountPageState extends State<AddAccountPage> with Busy {
  /// Typing an email, then where the code went.
  bool _isTypingEmail = false;
  String? _email;

  void _back() => Navigator.pop(context);

  Future<void> _signedIn(SignedIn? who) async {
    if (who == null) return;
    final (store, server) = (MoneyScope.read(context), ServerScope.of(context));
    store.show(await server.loadMoney());
    if (!mounted) return;
    _back();
    await widget.onAdded();
  }

  @override
  Widget build(BuildContext context) => switch ((_isTypingEmail, _email)) {
    (_, final email?) => TypeCodePage(email: email, onBack: () => setState(() => _email = null), onSignedIn: _signedIn),
    (true, _) => TypeEmailPage(
      onBack: () => setState(() => _isTypingEmail = false),
      onSent: (email) => setState(() => _email = email),
    ),
    _ => SetupPage(
      onBack: _back,
      title: 'Add an account',
      text: 'Sync your entries, and get them back if this ${RoomScope.deviceName(context)} is lost.',
      problem: problem,
      mayFail: true,
      buttons: [
        BigButton(
          'Continue with ${SignIn.google.name}',
          service: SignIn.google.logo,
          onTap: isBusy
              ? null
              : () => ask(() async => _signedIn(await ServerScope.of(context).signInWith(SignIn.google))),
        ),
        BigButton('Continue with email', isMain: false, onTap: () => setState(() => _isTypingEmail = true)),
      ],
    ),
  };
}
