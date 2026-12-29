import 'package:flutter/widgets.dart';
import 'package:web/web.dart';

import 'kept_on_phone.dart';

/// A browser never keeps it shut, so [whileShut] is never called.
Future<KeptOnPhone> keptHere({void Function(VoidCallback tryAgain)? whileShut}) async => _KeptInBrowser();

/// Only pages from Sumbeam's own address can read this, and `web/_headers` lets no other site's code run there.
class _KeptInBrowser implements KeptOnPhone {
  static const _start = 'sumbeam.';

  @override
  String? read(String name) => window.localStorage.getItem('$_start$name');

  @override
  void write(String name, String value) => window.localStorage.setItem('$_start$name', value);

  @override
  void remove(String name) => window.localStorage.removeItem('$_start$name');

  // The browser stores each change before it returns.
  @override
  Future<void> saved() async {}
}
