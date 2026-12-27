import 'dart:math';

import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import '../money/days.dart';
import '../money/taka.dart';
import 'bar_heights.dart';
import 'home_choice.dart';
import 'home_numbers.dart';

/// A bar for each day. Tap one, or slide a finger across them, to pick a day.
class DayBars extends StatelessWidget {
  const DayBars({super.key, required this.numbers, this.scale = 1, required this.onPick});

  final HomeNumbers numbers;

  /// How much higher than on a phone.
  final double scale;
  final ValueChanged<DateTime> onPick;

  List<DayTotal> get _days => numbers.days;
  bool get _isWeek => numbers.choice.period == Period.sevenDays;

  @override
  Widget build(BuildContext context) {
    final heights = BarHeights(numbers, scale: scale);
    final chosen = numbers.choice.day ?? numbers.today;
    final index = _days.indexWhere((d) => d.day == chosen);
    void pickAt(int i) => _pick(i.clamp(0, _days.length - 1));

    return LayoutBuilder(
      builder: (context, size) {
        void pickUnder(Offset finger) => pickAt((finger.dx / size.maxWidth * _days.length).floor());
        return Semantics(
          container: true,
          slider: true,
          label: 'Choose a day',
          value: _describe(_days[index]),
          increasedValue: _describe(_days[(index + 1).clamp(0, _days.length - 1)]),
          decreasedValue: _describe(_days[(index - 1).clamp(0, _days.length - 1)]),
          onIncrease: () => pickAt(index + 1),
          onDecrease: () => pickAt(index - 1),
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (tap) => pickUnder(tap.localPosition),
            onHorizontalDragUpdate: (drag) => pickUnder(drag.localPosition),
            child: Column(
              spacing: 6,
              children: [
                _bars(context, heights),
                SizedBox(
                  // The same under a week, where the names shrink to fit, and under a month.
                  height: MediaQuery.textScalerOf(context).scale(18).ceilToDouble(),
                  child: _isWeek ? _weekdays(context, heights) : _labels(context, heights, size.maxWidth),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Days after today can't be picked.
  void _pick(int i) {
    final day = _days[i].isLater ? numbers.today : _days[i].day;
    if (day != numbers.choice.day) onPick(day);
  }

  String _describe(DayTotal day) => [
    day.day.longName,
    if (numbers.choice.view != MoneyView.income) '${digits(day.spent)} taka spent',
    if (numbers.choice.view != MoneyView.spent) '${digits(day.income)} taka in',
  ].join(', ');

  /// What the bar shows when there is only one per day.
  int _amount(DayTotal day) => numbers.choice.view == MoneyView.income ? day.income : day.spent;

  bool _standsOut(DayTotal day, BarHeights heights) => numbers.choice.day == null
      ? _amount(day) == heights.highest && heights.highest > 0
      : day.day == numbers.choice.day;

  Widget _bars(BuildContext context, BarHeights heights) {
    final look = Look.of(context);
    final hasAmounts = _isWeek && !numbers.isBoth;
    // For the amounts above the bars, also where there are none.
    final room = MediaQuery.textScalerOf(context).scale(18).ceil() + 5.0;
    return SizedBox(
      // The same for every view and period, so nothing below it moves.
      height: max(heights.alone + room, heights.incomeAboveLine + heights.spentBelowLine + 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: _isWeek ? 8 : 4,
        children: [
          for (final day in _days)
            Expanded(
              child: numbers.isBoth
                  ? _bothBars(look, heights, day)
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      spacing: 4,
                      children: [
                        if (hasAmounts) _underBar(look, day, heights, digits(_amount(day))),
                        _Bar(
                          height: _amount(day) == 0 ? 3 : heights.heightOf(_amount(day)),
                          color: _shade(look, heights, day),
                          cutAt: heights.isBarCut(_amount(day)) ? 16 : null,
                        ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }

  /// Income stands on the line and spending hangs below it.
  Widget _bothBars(Look look, BarHeights heights, DayTotal day) {
    final isQuiet = numbers.choice.day != null && day.day != numbers.choice.day;
    final isPicked = day.day == numbers.choice.day;
    return Column(
      children: [
        SizedBox(
          height: heights.incomeAboveLine,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: _Bar(
              height: heights.incomeHeightOf(day.income),
              color: look.income[isQuiet ? 3 : (isPicked ? 0 : 1)].color,
              cutAt: heights.isIncomeBarCut(day.income) ? 12 : null,
            ),
          ),
        ),
        const SizedBox(height: 1),
        Container(height: 1, color: day.isLater ? look.line : look.axis),
        const SizedBox(height: 2),
        SizedBox(
          height: heights.spentBelowLine,
          child: Align(
            alignment: Alignment.topCenter,
            child: _Bar(
              height: heights.heightOf(day.spent),
              color: _shade(look, heights, day),
              cutAt: heights.isBarCut(day.spent) ? 34 : null,
            ),
          ),
        ),
      ],
    );
  }

  Color _shade(Look look, BarHeights heights, DayTotal day) {
    final amount = numbers.isBoth ? day.spent : _amount(day);
    if (day.isLater || amount == 0) return look.line;
    final shades = numbers.choice.view == MoneyView.income ? look.income : look.spending;
    if (numbers.choice.day == null) return shades[heights.shadeOf(amount)].color;
    return shades[day.day == numbers.choice.day ? 0 : 3].color;
  }

  Widget _weekdays(BuildContext context, BarHeights heights) => Row(
    spacing: 8,
    children: [
      for (final day in _days) Expanded(child: _underBar(Look.of(context), day, heights, day.day.weekdayName)),
    ],
  );

  Widget _underBar(Look look, DayTotal day, BarHeights heights, String text) {
    final standsOut = _standsOut(day, heights);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Words(text, size: WordSize.small, heavy: standsOut, color: standsOut ? look.ink : look.quietInk),
    );
  }

  /// The first day, the highest day in bold, and the last day. A label that would touch the bold one is left out.
  Widget _labels(BuildContext context, BarHeights heights, double width) {
    final look = Look.of(context);
    final hasIncomePeak = heights.highestIncome > 0;
    final peakAt = hasIncomePeak
        ? _days.indexWhere((d) => d.income == heights.highestIncome)
        : _days.indexWhere((d) => _amount(d) == heights.highest && heights.highest > 0);
    final isCut = heights.isCut || heights.isIncomeCut;

    String? peak;
    var peakPlace = 0.0;
    if (peakAt >= 0) {
      final day = _days[peakAt];
      peakPlace = (peakAt + 0.5) / _days.length;
      if (hasIncomePeak) {
        peak = '${day.day.shortName}, ${showTaka(day.income)} in${heights.isIncomeCut ? ', bar cut to fit' : ''}';
      } else if (day.day != numbers.today) {
        peak = '${day.day.shortName}, ${showTaka(_amount(day))}${heights.isCut ? ', bar cut to fit' : ''}';
      }
    }

    final showsFirst = peak == null || peakPlace > (isCut ? 0.58 : 0.30);
    final showsLast = peak == null || peakPlace <= 0.66;
    final edge = isCut ? 0.36 : 0.18;
    final last = numbers.lastDay == numbers.today ? 'Today' : numbers.lastDay.shortName;
    return Stack(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Words(showsFirst ? numbers.firstDay.shortName : '', size: WordSize.small, color: look.quietInk),
            Words(showsLast ? last : '', size: WordSize.small, color: look.quietInk),
          ],
        ),
        if (peak != null)
          Positioned.fill(
            child: Align(
              alignment: Alignment(peakPlace.clamp(edge, 1 - edge) * 2 - 1, 0),
              child: Words(peak, size: WordSize.small, heavy: true),
            ),
          ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.height, required this.color, this.cutAt});

  final double height;
  final Color color;

  /// How far from the top to draw the slanted gap that says "this bar is really longer".
  final double? cutAt;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final still = MediaQuery.disableAnimationsOf(context);
    return AnimatedContainer(
      duration: still ? Duration.zero : const Duration(milliseconds: 280),
      curve: Curves.ease,
      width: double.infinity,
      height: height,
      // The outline would swallow a bar this low.
      decoration: height < 4
          ? BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))
          : look.box(color, corner: 3, outlineWidth: 1.5),
      child: cutAt == null ? null : CustomPaint(painter: _CutPainter(cutAt!, look.page)),
    );
  }
}

class _CutPainter extends CustomPainter {
  _CutPainter(this.top, this.color);

  final double top;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(-2, top + 2)
        ..lineTo(size.width + 2, top - 2)
        ..lineTo(size.width + 2, top + 2)
        ..lineTo(-2, top + 6)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_CutPainter old) => old.top != top || old.color != color;
}
