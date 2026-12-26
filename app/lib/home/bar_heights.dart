import 'dart:math';

import 'home_choice.dart';
import 'home_numbers.dart';

/// Works out how high each day's bar is and how strong its colour is.
class BarHeights {
  factory BarHeights(HomeNumbers numbers, {double scale = 1}) {
    final view = numbers.choice.view;
    final values = [for (final day in numbers.days) view == MoneyView.income ? day.income : day.spent];
    final sorted = [...values]..sort((a, b) => b.compareTo(a));
    final incomes = view == MoneyView.both ? [for (final day in numbers.days) day.income] : const <int>[];
    return BarHeights._(
      view: view,
      highest: sorted[0],
      second: sorted[1],
      highestIncome: incomes.fold(0, max),
      scale: scale,
    );
  }

  BarHeights._({
    required this.view,
    required this.highest,
    required this.second,
    required this.highestIncome,
    required this.scale,
  });

  static const single = 76.0;
  static const _spentBelowLine = 54.0;
  static const _incomeAboveLine = 40.0;

  /// Above 1 on a wide screen, where the chart may be higher.
  final double scale;

  /// The highest a bar can be: alone, and in "Both" on each side of the line.
  double get alone => single * scale;
  double get spentBelowLine => _spentBelowLine * scale;
  double get incomeAboveLine => _incomeAboveLine * scale;

  final MoneyView view;
  final int highest;
  final int second;

  /// Only filled in "Both", where income has its own bars.
  final int highestIncome;

  /// One huge day would flatten all the others, so its bar is cut and marked. Income is often one large day anyway.
  late final bool isCut = view != MoneyView.income && second > 0 && highest > 4 * second;
  late final double _full = isCut ? second * 1.7 : highest.toDouble();
  late final double _incomeFull = _full > 0 ? _full : max(1, highestIncome).toDouble();
  late final bool isIncomeCut = highestIncome / _incomeFull * spentBelowLine > incomeAboveLine;

  double get _most => view == MoneyView.both ? spentBelowLine : alone;

  double heightOf(int amount) => amount == 0 ? 0 : max(5, (min(1, amount / _full) * _most).roundToDouble());

  double incomeHeightOf(int amount) =>
      amount == 0 ? 0 : (amount / _incomeFull * spentBelowLine).roundToDouble().clamp(3, incomeAboveLine).toDouble();

  bool isBarCut(int amount) => isCut && amount == highest;
  bool isIncomeBarCut(int amount) => amount / _incomeFull * spentBelowLine > incomeAboveLine;

  /// 0 is the strongest shade. The highest day gets it alone.
  int shadeOf(int amount) {
    if (amount == highest) return 0;
    return amount >= (isCut ? second : highest) * 0.34 ? 1 : 2;
  }
}
