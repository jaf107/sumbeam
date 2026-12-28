import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';
import 'kept/phone_copy.dart';
import 'local/device_calls.dart';
import 'lock/kept_here.dart';
import 'lock/kept_on_phone.dart';
import 'made_up/made_up_server.dart';
import 'server/real_server.dart';
import 'server/server_calls.dart';
import 'setup/this_device.dart';

/// Both come from tool/build_web.sh. Without them, Sumbeam runs with the invented December.
const _address = String.fromEnvironment('SERVER');
const _publicKey = String.fromEnvironment('PUBLIC_KEY');

/// Keeps everything on this device instead of our server. Off until Mahin turns it on with `--dart-define=ON_DEVICE=true`.
const _onDevice = bool.fromEnvironment('ON_DEVICE');

void main() {
  LicenseRegistry.addLicense(() async* {
    for (final font in ['Manrope', 'Outfit', 'NotoSansBengali']) {
      yield LicenseEntryWithLineBreaks([font], await rootBundle.loadString('fonts/$font-licence.txt'));
    }
  });
  final isReal = _address.isNotEmpty;
  final kept = isReal ? keptHere() : KeptWhileOpen();
  final copy = phoneCopy();
  runApp(
    SumbeamApp(
      server: isReal
          ? RealServer(
              _onDevice
                  ? DeviceCalls(address: _address, publicKey: _publicKey, kept: kept, copy: copy)
                  : ServerCalls(address: _address, publicKey: _publicKey, kept: kept),
              copy: copy,
              kept: kept,
            )
          : MadeUpServer(),
      kept: kept,
      device: thisDevice,
    ),
  );
}
