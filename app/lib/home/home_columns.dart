import 'package:flutter/widgets.dart';

/// Home on a wide screen: the numbers on the left and the cards beside them, or below them when it isn't wide enough.
class HomeColumns extends StatelessWidget {
  const HomeColumns({super.key, required this.main, required this.beside});

  final List<Widget> main;
  final List<Widget> beside;

  @override
  Widget build(BuildContext context) => Center(
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1240),
      child: LayoutBuilder(
        builder: (context, space) {
          final numbers = _column(main);
          if (space.maxWidth >= 820) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 32,
              children: [
                Expanded(child: numbers),
                if (beside.isNotEmpty) SizedBox(width: 372, child: _column(beside, space: 20)),
              ],
            );
          }
          return _column([
            numbers,
            if (space.maxWidth < 640)
              ...beside
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 20,
                children: [for (final card in beside) Expanded(child: card)],
              ),
          ]);
        },
      ),
    ),
  );

  Widget _column(List<Widget> children, {double space = 32}) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: space, children: children);
}
