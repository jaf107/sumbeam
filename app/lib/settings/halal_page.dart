import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import '../money/money_store.dart';
import '../shared/detail_page.dart';
import 'interest_choice.dart';
import 'settings.dart';

/// Changes what happens to interest. No entry is lost: only what counts as income changes.
class HalalPage extends StatelessWidget {
  const HalalPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = MoneyScope.of(context);
    final settings = store.now.settings;
    return DetailPage(
      title: 'Halal or Regular?',
      subtitle: 'It only changes how interest is treated.',
      children: [
        InterestChoice(
          chosen: settings.interestIs,
          onChoose: (choice) {
            if (choice == settings.interestIs) return;
            store.change(
              store.now.copyWith(settings: settings.copyWith(interestIs: choice)),
              notice: choice == InterestIs.givenAway ? 'Halal is on' : 'Regular is on',
            );
          },
        ),
        Paragraph(
          'Your answer can say something about your faith, so we use it for this and nothing else.',
          color: Look.of(context).quietInk,
        ),
      ],
    );
  }
}
