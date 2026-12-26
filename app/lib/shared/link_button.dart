import 'package:flutter/widgets.dart';

import '../look/words.dart';
import 'tap_area.dart';

/// A choice that stays in the background, such as "Not now". Only its words show.
class LinkButton extends StatelessWidget {
  const LinkButton(this.name, {super.key, required this.onTap});

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TapArea(
    onTap: onTap,
    label: name,
    child: Container(
      constraints: const BoxConstraints(minHeight: 46),
      alignment: Alignment.center,
      child: Text(name, textAlign: TextAlign.center, style: wordsStyle(context, WordSize.body, heavy: true)),
    ),
  );
}
