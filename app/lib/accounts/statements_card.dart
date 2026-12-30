import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../money/account.dart';
import '../money/days.dart';
import '../money/money_store.dart';
import '../money/statement.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import 'statement_page.dart';

/// The card's statements that came as a PDF (CC18), under its bill. Each opens the bank's own file.
class StatementsCard extends StatelessWidget {
  const StatementsCard(this.card, {super.key});

  final Account card;

  @override
  Widget build(BuildContext context) {
    final statements = [...MoneyScope.of(context).now.statements.where((s) => s.card == card.name)];
    if (statements.isEmpty) return const SizedBox.shrink();
    return ListCard(
      children: [
        CardHeading(
          'Statements',
          badges: [Badge('${statements.length}', Fill(Look.of(context).tint, Look.of(context).ink))],
        ),
        for (final s in statements)
          ListRow(
            icon: AppIcon.bill,
            name: s.billedOn.monthName,
            detail: statementSays(s),
            needsAnswer: s.toCheck > 0,
            hasArrow: true,
            onTap: () => openPage(context, StatementPage(s)),
          ),
      ],
    );
  }
}

/// "2 to check", "All 23 match", or only the bill when no line could be read.
String statementSays(CardStatement s) => s.toCheck > 0
    ? '${s.toCheck} to check'
    : s.lines == 0
    ? 'Bill read'
    : 'All ${s.lines} match';
