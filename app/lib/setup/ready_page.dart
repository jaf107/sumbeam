import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/big_button.dart';
import '../shared/small_parts.dart';
import 'setup_page.dart';

/// The last page: where the person stands today.
class ReadyPage extends StatelessWidget {
  const ReadyPage({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final owed = money.accounts.where((a) => a.isCard).fold(0, (sum, a) => sum + (a.amount ?? 0));
    final missing = money.withoutAmount;
    final questions = money.openQuestions.length;
    return SetupPage(
      title: 'You’re ready',
      buttons: [BigButton('Go to Home', onTap: onDone)],
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Paragraph('You have', color: Look.of(context).quietInk),
            ShrinkToFit(child: Words(showTaka(money.have), size: WordSize.huge, heavy: true)),
            Paragraph(
              owed == 0 ? 'Nothing owed on cards' : 'You owe ${showTaka(owed)} on your cards',
              color: Look.of(context).quietInk,
            ),
          ],
        ),
        ListCard(
          children: [
            if (money.entries.isEmpty)
              const FactRow('Entries start today', 'Tap the plus button when you spend cash', icon: AppIcon.plus)
            else
              FactRow(
                '${money.entries.length} entries from the last 90 days',
                'Sorted into categories. Card bills and moves between your accounts aren’t counted as spending.',
                icon: AppIcon.list,
              ),
            if (questions > 0)
              FactRow(
                questions == 1 ? '1 needs your answer' : '$questions need your answer',
                'Quick questions, whenever you have a minute',
                icon: AppIcon.inbox,
              ),
            if (missing.isNotEmpty)
              FactRow(
                missing.length == 1
                    ? '${missing.single.name} has no amount yet'
                    : '${missing.length} accounts have no amount yet',
                'It stays out of the total until you add it',
                icon: AppIcon.clock,
                needsAnswer: true,
              ),
          ],
        ),
      ],
    );
  }
}
