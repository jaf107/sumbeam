import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import 'tap_area.dart';

/// One line of a list with a switch at its end.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.icon,
    required this.name,
    required this.detail,
    required this.isOn,
    this.hasLine = true,
    required this.onChange,
    this.onOpen,
  });

  final AppIcon icon;
  final String name;
  final String detail;
  final bool isOn;
  final bool hasLine;
  final ValueChanged<bool> onChange;

  /// Opens a page about it. Then only the switch itself turns it on and off.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final onOpen = this.onOpen;
    final line = BoxDecoration(
      border: Border(top: BorderSide(color: hasLine ? look.line : look.card)),
    );
    if (onOpen == null) {
      return TapArea(
        onTap: () => onChange(!isOn),
        label: '$name. $detail',
        isOn: isOn,
        child: _padded(
          line,
          Row(
            spacing: 12,
            children: [
              Expanded(child: _words(context, look)),
              _Switch(isOn: isOn),
            ],
          ),
        ),
      );
    }
    return DecoratedBox(
      decoration: line,
      child: Row(
        children: [
          Expanded(
            child: TapArea(
              onTap: onOpen,
              label: 'Edit $name. $detail',
              child: _padded(null, _words(context, look, canOpen: true)),
            ),
          ),
          TapArea(
            onTap: () => onChange(!isOn),
            label: '$name is mine',
            isOn: isOn,
            child: Padding(
              padding: const EdgeInsets.only(left: 12, top: 8, bottom: 8),
              child: _Switch(isOn: isOn),
            ),
          ),
        ],
      ),
    );
  }

  Widget _padded(Decoration? decoration, Widget child) => Container(
    constraints: const BoxConstraints(minHeight: 57),
    padding: const EdgeInsets.symmetric(vertical: 8),
    decoration: decoration,
    child: child,
  );

  Widget _words(BuildContext context, Look look, {bool canOpen = false}) => Row(
    spacing: 12,
    children: [
      Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: look.box(look.tint, outlineWidth: 1.5),
        child: LineIcon(icon, size: 20, color: look.ink),
      ),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: wordsStyle(context, WordSize.body, heavy: true)),
            Text(detail, style: wordsStyle(context, WordSize.small, color: look.quietInk)),
          ],
        ),
      ),
      if (canOpen) LineIcon(AppIcon.note, size: 18, color: look.quietInk),
    ],
  );
}

class _Switch extends StatelessWidget {
  const _Switch({required this.isOn});

  final bool isOn;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 150),
      width: 48,
      height: 28,
      padding: const EdgeInsets.all(3),
      alignment: isOn ? Alignment.centerRight : Alignment.centerLeft,
      decoration: look.box(isOn ? look.main.color : look.quietInk, corner: look.innerCorner),
      child: Container(
        width: look.outline == null ? 22 : 18,
        decoration: BoxDecoration(
          color: isOn ? look.main.text : look.page,
          borderRadius: BorderRadius.circular(look.innerCorner - 3),
        ),
      ),
    );
  }
}
