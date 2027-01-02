import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../lock/kept_on_phone.dart';
import '../lock/lock.dart';
import '../look/icons.dart';
import '../money/money_store.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import 'locked_key.dart';
import 'passkey.dart';
import 'way_back_page.dart';

const _wayBackName = 'way-back';

/// The locked data key. A copy goes to our server.
LockedKey? wayBackIn(KeptOnPhone kept) => switch (kept.read(_wayBackName)) {
  final text? => LockedKey.fromJson(jsonDecode(text) as Map<String, Object?>),
  null => null,
};

/// Keeps [locked], which came from our server, as this device's own way back in.
void keepWayBackHere(KeptOnPhone kept, LockedKey locked) => kept
  ..write(_wayBackName, jsonEncode(locked.toJson()))
  ..write(wayBackSentName, 'yes');

/// Sends the locked data key to our server, once. Without internet it stays here and goes the next time. Our server has
/// one only while the person syncs, so it goes when sync is [starting] or on.
Future<void> sendWayBack(KeptOnPhone kept, Server server, {bool starting = false}) async {
  final locked = wayBackIn(kept);
  if (locked == null || kept.read(wayBackSentName) != null) return;
  try {
    if (!starting && !await server.isSyncing()) return;
    await server.keepWayBack(locked);
    kept.write(wayBackSentName, 'yes');
  } on ServerProblem {
    // Tried again when the row is shown next.
  }
}

/// Opens the page that locks the data key with a way back in. [onLocked] is called once it is locked and kept.
Future<void> openWayBack(BuildContext context, {required VoidCallback onLocked}) async {
  final (kept, store, server) = (LockScope.of(context).kept, MoneyScope.read(context), ServerScope.of(context));
  final hasPasskey = await passkeysCanLock();
  if (!context.mounted) return;
  openFullPage(
    context,
    Builder(
      builder: (page) => WayBackPage(
        dataKey: dataKeyIn(kept),
        hasPasskey: hasPasskey,
        onBack: () => Navigator.of(page).pop(),
        onLocked: (locked) async {
          kept
            ..write(_wayBackName, jsonEncode(locked.toJson()))
            ..remove(wayBackSentName);
          unawaited(sendWayBack(kept, server));
          if (page.mounted) Navigator.of(page).pop();
          onLocked();
          store.say(switch (locked.way) {
            WayBack.passkey => 'Your passkey can open your data',
            WayBack.passcode => 'Your passcode can open your data',
            WayBack.paper => 'Your recovery key can open your data',
          });
        },
      ),
    ),
  );
}

/// "A way back in", in Privacy and security. Sync's setup opens the same page.
class WayBackRow extends StatefulWidget {
  const WayBackRow({super.key});

  @override
  State<WayBackRow> createState() => _WayBackRowState();
}

class _WayBackRowState extends State<WayBackRow> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) sendWayBack(LockScope.of(context).kept, ServerScope.of(context));
    });
  }

  Future<void> _open() => openWayBack(
    context,
    onLocked: () {
      if (mounted) setState(() {});
    },
  );

  @override
  Widget build(BuildContext context) => ListRow(
    icon: AppIcon.back,
    name: 'A way back in',
    detail: switch (wayBackIn(LockScope.of(context).kept)?.way) {
      WayBack.passkey => 'Passkey',
      WayBack.passcode => 'Passcode',
      WayBack.paper => 'Recovery key',
      null => 'For when every device is lost',
    },
    hasArrow: true,
    onTap: _open,
  );
}
