import 'dart:math';

import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import '../money/days.dart';
import '../money/taka.dart';
import '../shared/tap_area.dart';
import 'month_numbers.dart';

/// What was left of each month's income. A tap opens that month.
class KeptBars extends StatelessWidget {
  const KeptBars({super.key, required this.months, required this.chosen, required this.onChoose});

  final List<MonthTotal> months;
  final DateTime chosen;
  final ValueChanged<DateTime> onChoose;

  static const _height = 76.0;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final top = months.fold(1, (top, m) => max(top, m.kept.abs()));
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: 8,
        children: [for (final month in months) Expanded(child: _bar(look, month, top))],
      ),
    );
  }

  Widget _bar(Look look, MonthTotal month, int top) {
    final isChosen = month.month == chosen;
    final isOver = month.kept < 0;
    return TapArea(
      onTap: () => onChoose(month.month),
      isChosen: isChosen,
      label: '${month.month.monthName}, ${isOver ? 'overspent' : 'kept'} ${showTaka(month.kept.abs())}',
      child: Column(
        children: [
          ShrinkToFit(
            child: Words(_short(month.kept), size: WordSize.small, heavy: isChosen),
          ),
          const SizedBox(height: 4),
          Container(
            height: max(3, month.kept.abs() / top * _height),
            decoration: look.box(
              isOver
                  ? look.spending[2].color
                  : isChosen
                  ? look.income[1].color
                  : look.income[4].color,
              corner: 6,
              outlineWidth: 1.5,
            ),
          ),
          const SizedBox(height: 4),
          ShrinkToFit(
            child: Words(month.month.shortMonth, size: WordSize.small, heavy: isChosen, color: look.quietInk),
          ),
        ],
      ),
    );
  }

  /// "54k", which is all that fits above a bar.
  String _short(int amount) => '${amount < 0 ? '−' : ''}${(amount.abs() / taka(1000)).round()}k';
}
