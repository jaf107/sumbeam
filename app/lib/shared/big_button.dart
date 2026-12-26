import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import 'tap_area.dart';

/// A button as wide as its place. The main one stands out, and a screen has at most one of those.
class BigButton extends StatelessWidget {
  const BigButton(this.name, {super.key, this.isMain = true, required this.onTap});

  final String name;
  final bool isMain;

  /// Null makes the button quiet, for when it can't do anything yet.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final onTap = this.onTap;
    final fill = onTap == null
        ? Fill(look.tint, look.quietInk)
        : isMain
        ? look.main
        : Fill(look.tint, look.ink);
    final button = Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      alignment: Alignment.center,
      decoration: look.box(fill.color),
      child: Text(
        name,
        textAlign: TextAlign.center,
        style: wordsStyle(context, WordSize.body, heavy: true, color: fill.text),
      ),
    );
    if (onTap == null) {
      return Semantics(button: true, enabled: false, label: name, excludeSemantics: true, child: button);
    }
    return TapArea(onTap: onTap, label: name, child: button);
  }
}

/// Two buttons side by side, or below each other when the text is large.
class ButtonPair extends StatelessWidget {
  const ButtonPair(this.first, this.second, {super.key});

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) => hasLargeText(context)
      ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [first, second])
      : Row(
          spacing: 8,
          children: [
            Expanded(child: first),
            Expanded(child: second),
          ],
        );
}
