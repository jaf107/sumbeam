import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/account.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../shared/account_icon.dart';
import '../shared/big_button.dart';
import '../shared/choice_sheet.dart';
import '../shared/detail_page.dart';
import '../shared/segments.dart';
import '../shared/small_parts.dart';
import 'settings.dart';

/// Which colours the logos have, and what each account looks like.
class AccountIconsPage extends StatelessWidget {
  const AccountIconsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = MoneyScope.of(context);
    final money = store.now;
    final accounts = money.accounts.where((a) => a.kind != AccountKind.cash);
    return DetailPage(
      title: 'Account icons',
      subtitle: 'Shown wherever an account appears.',
      children: [
        Segments(
          options: [for (final colours in LogoColours.values) Segment(colours, colours.name)],
          current: money.settings.logoColours,
          onChoose: (colours) => store.change(money.copyWith(settings: money.settings.copyWith(logoColours: colours))),
        ),
        for (final (name, some) in [
          ('Banks and MFS', accounts.where((a) => !a.isCard)),
          ('Cards', accounts.where((a) => a.isCard)),
        ])
          if (some.isNotEmpty)
            ListCard(
              children: [
                CardHeading(name),
                for (final account in some) _row(context, account, money.settings.logoColours),
              ],
            ),
      ],
    );
  }

  Widget _row(BuildContext context, Account account, LogoColours colours) {
    final hasLogo = account.ownLogo != null;
    return ListRow(
      picture: AccountIcon(account),
      name: account.name,
      detail: !hasLogo
          ? 'No logo yet, so it has a simple icon'
          : account.logo == null
          ? 'Simple icon'
          : colours == LogoColours.chosen
          ? 'Tap to change the colour'
          : '',
      hasArrow: hasLogo,
      onTap: hasLogo ? () => _ask(context, account.name) : null,
    );
  }

  void _ask(BuildContext context, String name) => showSheet(
    context,
    title: name,
    content: (sheet) {
      final store = MoneyScope.of(sheet);
      final account = store.now.accountCalled(name);
      if (account == null) return const SizedBox();
      final isPlain = account.logo == null;
      final picks = !isPlain && store.now.settings.logoColours == LogoColours.chosen;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Paragraph(
            picks
                ? 'Choose a colour for it.'
                : isPlain
                ? 'It has a simple icon now.'
                : 'Choose “I choose” above the list to give it another colour.',
            color: Look.of(sheet).quietInk,
          ),
          if (picks)
            ChoiceButtons([
              for (final (i, (colour, color)) in logoColours.indexed)
                SheetChoice(
                  name: colour,
                  icon: i == logoColourOf(account) ? AppIcon.check : null,
                  fill: Fill(color, const Color(0xffffffff)),
                  isChosen: i == logoColourOf(account),
                  onTap: () => store.change(store.now.withIcon(name, colour: i)),
                ),
            ]),
          BigButton(
            isPlain ? 'Use the logo' : 'Use a simple icon',
            isMain: false,
            onTap: () => store.change(store.now.withIcon(name, isPlain: !isPlain)),
          ),
          BigButton('Done', onTap: () => Navigator.pop(sheet)),
        ],
      );
    },
  );
}
