// Shows the app with buttons that switch between the themes, for looking at screens before Settings is built.
// Run it with: flutter run -t tool/preview.dart
import 'package:flutter/widgets.dart';
import 'package:sumbeam/app.dart';
import 'package:sumbeam/look/look.dart';
import 'package:sumbeam/look/looks.dart';
import 'package:sumbeam/look/words.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/shared/tap_area.dart';

void main() => runApp(const Preview());

class Preview extends StatefulWidget {
  const Preview({super.key});

  @override
  State<Preview> createState() => _PreviewState();
}

class _PreviewState extends State<Preview> {
  LookName _look = LookName.sumbeam;
  bool _dark = false;

  @override
  Widget build(BuildContext context) => MediaQuery.fromView(
    view: View.of(context),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: LookScope(
        look: lookFor(_look, dark: _dark),
        child: Builder(
          builder: (context) => ColoredBox(
            color: Look.of(context).tint,
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  Row(
                    children: [
                      for (final look in LookName.values)
                        _button(
                          context,
                          lookFor(look, dark: false).name,
                          _look == look,
                          () => setState(() => _look = look),
                        ),
                      _button(context, 'Dark', _dark, () => setState(() => _dark = !_dark)),
                    ],
                  ),
                  Expanded(
                    child: SumbeamApp(data: december, look: _look, dark: _dark),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _button(BuildContext context, String name, bool isOn, VoidCallback onTap) => Expanded(
    child: TapArea(
      onTap: onTap,
      label: name,
      isChosen: isOn,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Words(name, size: WordSize.small, heavy: isOn, align: TextAlign.center),
      ),
    ),
  );
}
