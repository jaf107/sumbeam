import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';
import 'made_up/made_up_server.dart';
import 'setup/this_device.dart';

void main() {
  LicenseRegistry.addLicense(() async* {
    for (final font in ['Manrope', 'Outfit', 'NotoSansBengali']) {
      yield LicenseEntryWithLineBreaks([font], await rootBundle.loadString('fonts/$font-licence.txt'));
    }
  });
  runApp(SumbeamApp(server: MadeUpServer(), device: thisDevice));
}
