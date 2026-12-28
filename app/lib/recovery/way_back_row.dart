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

const _dataKeyName = 'data-key';
const _wayBackName = 'way-back';
const _sentName = 'way-back-sent';

/// The person's data key, made the first time it is needed (G13).
// ponytail: kept with the other small things (in the browser's storage on the web). The phone apps keep it in the
// iPhone's Keychain or Android's Keystore, and sync will lock the data with it.
List<int> dataKeyIn(KeptOnPhone kept) {
  final found = kept.read(_dataKeyName);
  if (found != null) return base64Decode(found);
  final made = newDataKey();
  kept.write(_dataKeyName, base64Encode(made));
  return made;
}

/// The locked data key. A copy goes to our server.
LockedKey? wayBackIn(KeptOnPhone kept) => switch (kept.read(_wayBackName)) {
  final text? => LockedKey.fromJson(jsonDecode(text) as Map<String, Object?>),
  null => null,
};

/// Sends the locked data key to our server, once. Without internet it stays here and goes the next time.
Future<void> sendWayBack(KeptOnPhone kept, Server server) async {
  final locked = wayBackIn(kept);
  if (locked == null || kept.read(_sentName) != null) return;
  try {
    await server.keepWayBack(locked);
    kept.write(_sentName, 'yes');
  } on ServerProblem {
    // Tried again when the row is shown next.
  }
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

  Future<void> _open() async {
    final (kept, store, server) = (LockScope.of(context).kept, MoneyScope.read(context), ServerScope.of(context));
    final hasPasskey = await passkeysCanLock();
    if (!mounted) return;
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
              ..remove(_sentName);
            unawaited(sendWayBack(kept, server));
            if (page.mounted) Navigator.of(page).pop();
            if (mounted) setState(() {});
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
