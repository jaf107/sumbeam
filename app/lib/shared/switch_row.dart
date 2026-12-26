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
  });

  final AppIcon icon;
  final String name;
  final String detail;
  final bool isOn;
  final bool hasLine;
  final ValueChanged<bool> onChange;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return TapArea(
      onTap: () => onChange(!isOn),
      label: '$name. $detail',
      isOn: isOn,
      child: Container(
        constraints: const BoxConstraints(minHeight: 57),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: hasLine ? look.line : look.card)),
        ),
        child: Row(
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
            _Switch(isOn: isOn),
          ],
        ),
      ),
    );
  }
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
