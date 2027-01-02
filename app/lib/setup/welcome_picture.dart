import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/taka.dart';
import '../shared/account_icon.dart';

/// The top of the first page: a bank email turns into an entry, and today's bar grows. Only a picture.
///
/// It plays the three examples once and stays on the last, so tests can wait for it to end. Every part keeps its
/// place the whole time, so nothing moves the buttons below.
class WelcomePicture extends StatefulWidget {
  const WelcomePicture({super.key, this.barsHeight = 90});

  /// Lower on a phone with more links below, so that the words under the picture still fit.
  final double barsHeight;

  @override
  State<WelcomePicture> createState() => _WelcomePictureState();
}

/// Invented shops. Never a real message.
const _examples = [
  (shop: 'Corner Mart', kind: 'Groceries', icon: AppIcon.shopping, taka: 960),
  (shop: 'City Ride', kind: 'Transport', icon: AppIcon.car, taka: 220),
  (shop: 'Tea House', kind: 'Food', icon: AppIcon.food, taka: 450),
];

/// What was spent today before the first example.
const _before = 1200;

/// The other days of the week, as parts of the tallest bar.
const _week = [.34, .58, .2, .46, .7, .3];

class _WelcomePictureState extends State<WelcomePicture> with SingleTickerProviderStateMixin {
  late final _time = AnimationController(
    vsync: this,
    duration: Duration(seconds: 3 * _examples.length),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _time.value = 1;
    } else if (_time.value == 0) {
      _time.forward();
    }
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AnimatedBuilder(animation: _time, builder: (context, _) => _frame(context)),
  );

  Widget _frame(BuildContext context) {
    final look = Look.of(context);
    final shown = (_time.value * _examples.length).clamp(0, _examples.length - .0001);
    final index = shown.floor();
    final t = shown - index;
    final example = _examples[index];
    final isLast = index == _examples.length - 1;

    // Each example: the email comes, then the entry, then the bar grows. All but the last fade away again.
    double part(double from, double to) => ((t - from) / (to - from)).clamp(0, 1);
    final out = isLast ? 0.0 : part(.85, 1);
    final email = part(0, .15) - out;
    final entry = part(.3, .45) - out;
    final grown = Curves.easeOut.transform(part(.45, .6));
    final spentBefore = _before + [for (final e in _examples.take(index)) e.taka].fold<int>(0, (a, b) => a + b);
    final spent = spentBefore + (example.taka * grown).round();
    final most = _before + [for (final e in _examples) e.taka].fold<int>(0, (a, b) => a + b);

    Text line(String text, WordSize size, {bool heavy = false, Color? color}) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: wordsStyle(context, size, heavy: heavy, color: color),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Opacity(
          opacity: email,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: look.box(look.tint),
            child: Row(
              spacing: 12,
              children: [
                LineIcon(AppIcon.mail, size: 18, color: look.quietInk),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      line('Email from your bank', WordSize.small, color: look.quietInk),
                      line(
                        'BDT ${digits(example.taka * 100)}.00 paid at ${example.shop.toUpperCase()}',
                        WordSize.small,
                        heavy: true,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Opacity(
          opacity: entry,
          child: Transform.translate(
            offset: Offset(0, 8 * (1 - part(.3, .45))),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: look.box(look.card, outlineWidth: 1),
              child: Row(
                spacing: 12,
                children: [
                  IconTile(example.icon),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        line(example.shop, WordSize.body, heavy: true),
                        line(example.kind, WordSize.small, color: look.quietInk),
                      ],
                    ),
                  ),
                  line(showTaka(example.taka * 100), WordSize.body, heavy: true),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        line('Spent today', WordSize.small, color: look.quietInk),
        line(showTaka(spent * 100), WordSize.title, heavy: true),
        const SizedBox(height: 8),
        SizedBox(
          height: widget.barsHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 6,
            children: [
              for (final height in [..._week, spent / most])
                Expanded(
                  child: FractionallySizedBox(
                    heightFactor: height,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        // Taller bars are stronger, as on Home.
                        color: look.spending[(4 - (height * 4).floor()).clamp(0, 4).toInt()].color,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
