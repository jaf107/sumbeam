import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/service_logo.dart';
import '../look/words.dart';
import 'tap_area.dart';

/// A button as wide as its place. The main one stands out, and a screen has at most one of those.
class BigButton extends StatelessWidget {
  const BigButton(
    this.name, {
    super.key,
    this.isMain = true,
    this.isDestructive = false,
    this.service,
    required this.onTap,
  });

  final String name;
  final bool isMain;

  /// Deletes or ends something for good, such as "Delete it". Filled with the money-out colour.
  final bool isDestructive;

  /// Puts the service's icon before the name, in the button colours Google asks for.
  final ServiceLogo? service;

  /// Null makes the button quiet, for when it can't do anything yet.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final onTap = this.onTap;
    final service = this.service;
    final fill = service != null
        ? (look.isDark
              ? const Fill(Color(0xff131314), Color(0xffe3e3e3))
              : const Fill(Color(0xffffffff), Color(0xff1f1f1f)))
        : onTap == null
        ? Fill(look.tint, look.quietInk)
        : isDestructive
        ? look.spending[1]
        : isMain
        ? look.main
        : Fill(look.tint, look.ink);
    final words = Text(
      name,
      textAlign: TextAlign.center,
      style: wordsStyle(context, WordSize.body, heavy: true, color: fill.text),
    );
    final button = Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      alignment: Alignment.center,
      decoration: service == null
          ? look.box(fill.color)
          : BoxDecoration(
              color: fill.color,
              borderRadius: BorderRadius.circular(look.corner),
              border: Border.all(color: look.isDark ? const Color(0xff8e918f) : const Color(0xff747775)),
            ),
      child: service == null
          ? words
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 10,
              children: [
                ServiceIcon(service, size: 20),
                Flexible(child: words),
              ],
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
