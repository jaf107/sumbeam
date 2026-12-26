import 'package:flutter/widgets.dart';

import 'detail_page.dart';

/// Stands in for every screen that is still to come. Delete this file when the last one is built.
class NotBuiltYet extends StatelessWidget {
  const NotBuiltYet(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) => DetailPage(title: name, subtitle: 'This screen isn’t built yet.');
}
