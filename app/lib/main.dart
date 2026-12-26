import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';
import 'kept/phone_copy.dart';
import 'lock/kept_here.dart';
import 'lock/kept_on_phone.dart';
import 'made_up/made_up_server.dart';
import 'server/real_server.dart';
import 'server/server_calls.dart';
import 'setup/this_device.dart';

/// Both come from tool/build_web.sh. Without them, Sumbeam runs with the invented December.
const _address = String.fromEnvironment('SERVER');
const _publicKey = String.fromEnvironment('PUBLIC_KEY');

void main() {
  LicenseRegistry.addLicense(() async* {
    for (final font in ['Manrope', 'Outfit', 'NotoSansBengali']) {
      yield LicenseEntryWithLineBreaks([font], await rootBundle.loadString('fonts/$font-licence.txt'));
    }
  });
  final isReal = _address.isNotEmpty;
  final kept = isReal ? keptHere() : KeptWhileOpen();
  runApp(
    SumbeamApp(
      server: isReal
          ? RealServer(
              ServerCalls(address: _address, publicKey: _publicKey, kept: kept),
              copy: phoneCopy(),
              kept: kept,
            )
          : MadeUpServer(),
      kept: kept,
      device: thisDevice,
    ),
  );
}
