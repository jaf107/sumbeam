import 'dart:math';

import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import '../money/days.dart';
import '../money/taka.dart';
import 'month_numbers.dart';

/// Two lines that climb through the month: this one, and the month before in grey.
class RunningChart extends StatelessWidget {
  const RunningChart(this.numbers, {super.key});

  final MonthNumbers numbers;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final before = numbers.before;
    return Semantics(
      container: true,
      label: '${numbers.title}. ${numbers.subtitle}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 120,
            child: CustomPaint(
              painter: _Lines(
                now: numbers.running,
                before: numbers.runningBefore ?? const [],
                nowColor: look.spending[1].color,
                beforeColor: look.axis,
              ),
            ),
          ),
          const SizedBox(height: 4),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.4,
            child: Row(
              children: [
                for (final (i, date) in const [1, 10, 20, 31].indexed) ...[
                  if (i > 0) const Spacer(),
                  Words('$date', size: WordSize.small, color: look.quietInk),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          _Key(
            look.spending[1].color,
            '${numbers.month.monthName}${numbers.isNow ? ' so far' : ''}, ${showTaka(numbers.total.spent)}',
          ),
          if (before != null) _Key(look.axis, '${before.month.monthName}, ${showTaka(before.spent)}'),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// Which line is which.
class _Key extends StatelessWidget {
  const _Key(this.color, this.words);

  final Color color;
  final String words;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      Container(
        width: 16,
        height: 3,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
      ),
      Expanded(child: Paragraph(words)),
    ],
  );
}

class _Lines extends CustomPainter {
  const _Lines({required this.now, required this.before, required this.nowColor, required this.beforeColor});

  final List<int> now;
  final List<int> before;
  final Color nowColor;
  final Color beforeColor;

  static const _dot = 5.0;

  @override
  void paint(Canvas canvas, Size size) {
    final top = [1, if (now.isNotEmpty) now.last, if (before.isNotEmpty) before.last].reduce(max);
    // Every month is drawn 31 days wide, so the same date is at the same place on both lines.
    Offset at(int i, int amount) =>
        Offset(_dot + i / 30 * (size.width - 2 * _dot), size.height - _dot - amount / top * (size.height - 2 * _dot));
    void line(List<int> amounts, Color color, double width) {
      if (amounts.isEmpty) return;
      final path = Path()..moveTo(at(0, amounts.first).dx, at(0, amounts.first).dy);
      for (final (i, amount) in amounts.indexed.skip(1)) {
        path.lineTo(at(i, amount).dx, at(i, amount).dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    line(before, beforeColor, 2);
    line(now, nowColor, 3);
    if (now.isNotEmpty) canvas.drawCircle(at(now.length - 1, now.last), _dot, Paint()..color = nowColor);
  }

  @override
  bool shouldRepaint(_Lines old) =>
      old.now != now || old.before != before || old.nowColor != nowColor || old.beforeColor != beforeColor;
}
