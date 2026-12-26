import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../money/investment.dart';
import '../money/halal.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/open_page.dart';
import '../shared/share_bar.dart';
import '../shared/small_parts.dart';
import '../shared/split_page.dart';
import 'investment_page.dart';

class InvestmentsCard extends StatelessWidget {
  const InvestmentsCard({super.key, required this.investments, this.hasHeading = true});

  final List<Investment> investments;
  final bool hasHeading;

  @override
  Widget build(BuildContext context) {
    final isHalal = MoneyScope.of(context).now.isHalal;
    final shades = Look.of(context).income;
    final sorted = [...investments]..sort((a, b) => b.value.compareTo(a.value));
    final amounts = [
      for (final one in sorted)
        if (one.value > 0) one.value,
    ];
    return ListCard(
      children: [
        if (hasHeading)
          CardHeading('Invested', badges: [Badge(showTaka(sorted.fold(0, (sum, i) => sum + i.value)), shades[1])]),
        if (amounts.length > 1) ShareBar(amounts: amounts, shades: shades),
        for (final (i, one) in sorted.indexed)
          ListRow(
            icon: one.kind == InvestmentKind.hasEnd ? AppIcon.calendar : AppIcon.chart,
            iconFill: ShareBar.shadeAt(i, shades),
            name: one.name,
            detail: isHalal ? '${_answer(one)}. ${one.detail}' : one.detail,
            needsAnswer: one.needsWorth,
            amount: showTaka(one.value),
            hasLine: i > 0,
            hasArrow: true,
            isOpen: Beside.isOpen(context, InvestmentPage(one.name)),
            onTap: () => openPage(context, InvestmentPage(one.name)),
          ),
      ],
    );
  }

  String _answer(Investment one) => switch (one.isHalal) {
    true => 'Halal',
    false => 'Not halal',
    null => 'Not sure if halal',
  };
}
