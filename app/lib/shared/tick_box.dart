import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';

/// A square that a tick fills when it is chosen, for picking several at once. It takes the room of a row's icon,
/// so nothing moves when the icons turn into boxes.
class TickBox extends StatelessWidget {
  const TickBox(this.isOn, {super.key});

  final bool isOn;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return SizedBox.square(
      dimension: 38,
      child: Center(
        child: Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            color: isOn ? look.main.color : null,
            border: Border.all(color: isOn ? look.main.color : look.axis, width: 2),
          ),
          child: isOn ? LineIcon(AppIcon.check, size: 14, color: look.main.text, thickness: 3) : null,
        ),
      ),
    );
  }
}
