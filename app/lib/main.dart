import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';
import 'made_up/december.dart';

void main() {
  LicenseRegistry.addLicense(() async* {
    for (final font in ['Manrope', 'Outfit', 'NotoSansBengali']) {
      yield LicenseEntryWithLineBreaks([font], await rootBundle.loadString('fonts/$font-licence.txt'));
    }
  });
  runApp(SumbeamApp(data: december));
}
