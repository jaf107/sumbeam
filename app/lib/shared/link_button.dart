import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import 'tap_area.dart';

/// A choice that stays in the background, such as "Not now". Only its words show.
class LinkButton extends StatelessWidget {
  const LinkButton(this.name, {super.key, this.icon, required this.onTap});

  final String name;

  /// Before the words, when they need a picture.
  final AppIcon? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TapArea(
    onTap: onTap,
    label: name,
    child: Container(
      constraints: const BoxConstraints(minHeight: 46),
      alignment: Alignment.center,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          if (icon case final icon?) LineIcon(icon, size: 20, color: Look.of(context).ink),
          Flexible(
            child: Text(name, textAlign: TextAlign.center, style: wordsStyle(context, WordSize.body, heavy: true)),
          ),
        ],
      ),
    ),
  );
}
