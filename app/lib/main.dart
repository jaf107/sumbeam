import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';
import 'kept/phone_copy.dart';
import 'local/device_calls.dart';
import 'local/google_keys.dart';
import 'local/on_device.dart';
import 'lock/kept_here.dart';
import 'lock/kept_on_phone.dart';
import 'money/source.dart';
import 'lock/unlock_once_page.dart';
import 'made_up/made_up_server.dart';
import 'notify/phone_reminders.dart';
import 'server/outside_page.dart';
import 'server/real_server.dart';
import 'server/server_calls.dart';
import 'setup/this_device.dart';
import 'sync/hand_over.dart';

/// Both come from tool/build_web.sh. Without them, Sumbeam runs with the invented December.
const _address = String.fromEnvironment('SERVER');
const _publicKey = String.fromEnvironment('PUBLIC_KEY');

Future<void> main() async {
  LicenseRegistry.addLicense(() async* {
    for (final font in ['Manrope', 'Outfit', 'NotoSansBengali']) {
      yield LicenseEntryWithLineBreaks([font], await rootBundle.loadString('fonts/$font-licence.txt'));
    }
  });
  final isReal = _address.isNotEmpty;
  mayConnectGmail = mayConnectGmailHere;
  // Reading the Keychain needs Flutter's link to iOS, so it must be ready first.
  WidgetsFlutterBinding.ensureInitialized();
  // Right after a restart, until the first unlock, "Unlock your iPhone once" shows. The next runApp replaces it.
  final kept = isReal
      ? await keptHere(whileShut: (tryAgain) => runApp(UnlockOnceApp(onTryAgain: tryAgain)))
      : KeptWhileOpen();
  final copy = phoneCopy(kept);
  runApp(
    SumbeamApp(
      server: isReal
          ? RealServer(
              onDevice
                  ? DeviceCalls(
                      address: _address,
                      publicKey: _publicKey,
                      kept: kept,
                      copy: copy,
                      google: googleKeysHere(),
                    )
                  : ServerCalls(address: _address, publicKey: _publicKey, kept: kept),
              copy: copy,
              kept: kept,
            )
          : MadeUpServer(),
      kept: kept,
      device: thisDevice,
      // Before anything else changes the address.
      addRequest: onDevice ? readAddLink(takeAddLink()) : null,
      // The browser can't remind anyone while Sumbeam is closed.
      reminders: kIsWeb ? null : PhoneReminders(),
    ),
  );
}
