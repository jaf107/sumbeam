import 'package:flutter/widgets.dart';

import '../look/words.dart';
import '../money/account.dart';
import '../shared/account_icon.dart';
import '../shared/small_parts.dart';
import '../shared/text_box.dart';
import 'known_names.dart';
import 'name_picker.dart';

/// The second page for a credit card: the bank picked before, and which of its cards it is.
class CardPicker extends StatelessWidget {
  const CardPicker({super.key, required this.bank, required this.card, required this.onChanged});

  final String bank;
  final TextEditingController card;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final typed = card.text.trim();
    final isKnown = isKnownCard(typed);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        ListCard(
          children: [
            ListRow(
              picture: AccountIcon(Account(name: bank, kind: AccountKind.card, amount: null)),
              name: bank,
              hasLine: false,
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Words('Which card?', heavy: true),
        TextBox(controller: card, label: 'Which card?', hint: 'Search, or type its name', onChanged: onChanged),
        NameList(
          names: isKnown ? [typed, ...knownCards('').where((n) => n != typed)] : knownCards(typed),
          typed: typed,
          isKnown: isKnown,
          picture: (_) => IconTile(AccountKind.card.icon),
          onPick: (known) {
            pickInto(card, known);
            onChanged();
          },
        ),
      ],
    );
  }
}
