import 'package:flutter/widgets.dart';

import '../look/words.dart';
import '../money/account.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../shared/link_button.dart';
import '../shared/same_height.dart';
import '../shared/typing_page.dart';
import 'card_picker.dart';
import 'known_names.dart';
import 'name_picker.dart';

/// Asks for a new account's kind, then its name from a list. A credit card then asks which card on a second page.
/// Its amount is asked for on its own page.
class AddAccount extends StatefulWidget {
  const AddAccount({super.key});

  @override
  State<AddAccount> createState() => _AddAccountState();
}

class _AddAccountState extends State<AddAccount> {
  final _name = TextEditingController();
  final _card = TextEditingController();
  AccountKind _kind = AccountKind.bank;
  bool _isOnCard = false;

  static const _justName = 'Just a name. Leave out account and card numbers.';
  static const _justCard = 'Just a name. Leave out card numbers.';
  static const _taken = 'You already have an account with this name.';
  static const _number = 'Take out the number. Just a name is enough.';
  static const _cardTypes = {'visa': 'Visa', 'mastercard': 'Mastercard', 'amex': 'Amex'};

  @override
  void dispose() {
    _name.dispose();
    _card.dispose();
    super.dispose();
  }

  void _save(String name) {
    final store = MoneyScope.read(context);
    store.change(
      store.now.withAccount(Account(name: name, kind: _kind, amount: null)),
      notice: '$name added',
    );
    Navigator.pop(context);
  }

  bool _isTaken(String name) =>
      MoneyScope.of(context).now.accounts.any((a) => a.name.toLowerCase() == name.toLowerCase());

  // Back on the card page goes to the first page, not out.
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_isOnCard,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) setState(() => _isOnCard = false);
    },
    child: _isOnCard ? _cardPage() : _firstPage(),
  );

  Widget _firstPage() {
    final typed = _name.text.trim();
    final isCard = _kind == AccountKind.card;
    final isTaken = !isCard && _isTaken(typed);
    final number = hasNumber(typed);
    // "Visa" alone is the card type, not the bank.
    final cardType = isCard && knownNames(_kind, typed).isEmpty
        ? _cardTypes[typed.toLowerCase().split(' ').firstWhere(_cardTypes.containsKey, orElse: () => '')]
        : null;
    return TypingPage(
      saveName: isCard ? 'Next' : 'Add',
      onSave: typed.isEmpty || isTaken || number
          ? null
          : isCard
          ? () => setState(() => _isOnCard = true)
          : () => _save(typed),
      children: [
        Semantics(
          header: true,
          child: const ShrinkToFit(child: Words('Add an account', size: WordSize.title, heavy: true)),
        ),
        SteadyText(
          number
              ? _number
              : isTaken
              ? _taken
              : cardType != null
              ? '$cardType is the card type. Which bank gave it?'
              : _justName,
          others: const [_justName, _taken, _number, 'Mastercard is the card type. Which bank gave it?'],
        ),
        KindButtons(current: _kind, onChoose: (kind) => setState(() => _kind = kind)),
        NamePicker(kind: _kind, name: _name, card: _card, onChanged: () => setState(() {})),
      ],
    );
  }

  Widget _cardPage() {
    final bank = _name.text.trim();
    final card = _card.text.trim();
    final name = '$bank $card';
    final unsure = '$bank credit card';
    final isTaken = _isTaken(name);
    final number = hasNumber(card);
    return TypingPage(
      saveName: 'Add',
      onBack: () => setState(() => _isOnCard = false),
      onSave: card.isEmpty || isTaken || number ? null : () => _save(name),
      below: LinkButton(
        'Not sure which card',
        onTap: () {
          if (!_isTaken(unsure)) _save(unsure);
        },
      ),
      children: [
        Semantics(
          header: true,
          child: const ShrinkToFit(child: Words('Add a credit card', size: WordSize.title, heavy: true)),
        ),
        SteadyText(
          number
              ? _number
              : isTaken
              ? _taken
              : _justCard,
          others: const [_justCard, _taken, _number],
        ),
        CardPicker(bank: bank, card: _card, onChanged: () => setState(() {})),
      ],
    );
  }
}
