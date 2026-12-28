import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/account.dart';
import '../shared/account_icon.dart';
import '../shared/same_height.dart';
import '../shared/small_parts.dart';
import '../shared/tap_area.dart';
import '../shared/text_box.dart';
import 'known_names.dart';

/// The four kinds of account side by side. The chosen one is filled.
class KindButtons extends StatelessWidget {
  const KindButtons({super.key, required this.current, required this.onChoose});

  final AccountKind current;
  final void Function(AccountKind kind) onChoose;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      for (final kind in AccountKind.values)
        Expanded(
          child: _KindButton(kind, isChosen: kind == current, onTap: () => onChoose(kind)),
        ),
    ],
  );
}

class _KindButton extends StatelessWidget {
  const _KindButton(this.kind, {required this.isChosen, required this.onTap});

  final AccountKind kind;
  final bool isChosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final fill = isChosen ? look.main : Fill(look.tint, look.ink);
    final name = kind == AccountKind.card ? 'Credit card' : kind.name;
    return TapArea(
      onTap: onTap,
      label: name,
      isChosen: isChosen,
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        decoration: look.box(fill.color),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 4,
          children: [
            LineIcon(kind.icon, size: 22, color: fill.text),
            ShrinkToFit(
              alignment: Alignment.center,
              child: Words(name, size: WordSize.small, heavy: true, color: fill.text),
            ),
          ],
        ),
      ),
    );
  }
}

/// The name the account gets: for a card, the bank and then the card's own name.
String accountName(AccountKind kind, TextEditingController name, TextEditingController card) {
  final bank = name.text.trim();
  final extra = card.text.trim();
  return kind == AccountKind.card && extra.isNotEmpty ? '$bank $extra' : bank;
}

/// A name box with the banks or MFS of [kind] under it, and a row to keep what was typed. For a card, a second box
/// asks which card it is. Every part keeps its place for each kind, so nothing moves when the kind changes.
class NamePicker extends StatelessWidget {
  const NamePicker({
    super.key,
    required this.kind,
    required this.name,
    required this.card,
    required this.onChanged,
    this.startsOpen = false,
  });

  final AccountKind kind;
  final TextEditingController name;
  final TextEditingController card;
  final VoidCallback onChanged;
  final bool startsOpen;

  static String _question(AccountKind kind) => switch (kind) {
    AccountKind.bank => 'Which bank?',
    AccountKind.card => 'Which bank gave the card?',
    AccountKind.mobileWallet => 'Which wallet?',
    AccountKind.cash => 'What do you call it?',
  };

  void _pick(String known) {
    final typed = name.text;
    name.value = TextEditingValue(
      text: known,
      selection: TextSelection.collapsed(offset: known.length),
    );
    if (kind == AccountKind.card && card.text.trim().isEmpty) card.text = wordsBesides(typed, known);
    FocusManager.instance.primaryFocus?.unfocus();
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final typed = name.text.trim();
    final isKnown = isKnownName(kind, typed);
    // A picked name stays first, with the most used under it, so another one is one tap away.
    final names = isKnown ? [typed, ...knownNames(kind, '').where((n) => n != typed)] : knownNames(kind, typed);
    final keepsTyped = typed.isNotEmpty && !isKnown;
    final rows = <Widget>[
      for (final known in names.take(keepsTyped ? shownNames - 1 : shownNames))
        _NameRow(
          picture: AccountIcon(Account(name: known, kind: kind, amount: null)),
          name: known,
          isChosen: known == typed,
          onTap: () => _pick(known),
        ),
      if (keepsTyped)
        _NameRow(
          picture: const IconTile(AppIcon.plus),
          name: 'Use “$typed”',
          isChosen: false,
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        SameHeight(
          index: kind.index,
          children: [for (final kind in AccountKind.values) Words(_question(kind), heavy: true)],
        ),
        TextBox(
          controller: name,
          label: _question(kind),
          hint: kind == AccountKind.cash ? 'For example, Cash' : 'Search, or type its name',
          startsOpen: startsOpen,
          onChanged: onChanged,
        ),
        _Kept(
          isShown: kind != AccountKind.cash,
          child: ListCard(
            children: [
              for (final (i, row) in rows.indexed) i == 0 ? row : _Line(row),
              // Empty rows keep the card's height while fewer names fit.
              for (var i = rows.length; i < shownNames; i++) const _Kept(isShown: false, child: _Line(_EmptyRow())),
            ],
          ),
        ),
        _Kept(
          isShown: kind == AccountKind.card,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              const Words('Which card?', heavy: true),
              TextBox(
                controller: card,
                label: 'Which card?',
                hint: 'Optional, such as Visa Signature',
                onChanged: onChanged,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Keeps its room when hidden.
class _Kept extends StatelessWidget {
  const _Kept({required this.isShown, required this.child});

  final bool isShown;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Visibility(visible: isShown, maintainSize: true, maintainAnimation: true, maintainState: true, child: child);
}

class _Line extends StatelessWidget {
  const _Line(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: Look.of(context).line)),
    ),
    child: child,
  );
}

/// One name on one line, made smaller when it is long, so every row is as tall as the others.
class _NameRow extends StatelessWidget {
  const _NameRow({required this.picture, required this.name, required this.isChosen, required this.onTap});

  final Widget picture;
  final String name;
  final bool isChosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return TapArea(
      onTap: onTap,
      label: name,
      isChosen: isChosen,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          spacing: 12,
          children: [
            picture,
            // The hidden line keeps the row a whole line tall when a long name is made smaller.
            Expanded(
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  const Opacity(opacity: 0, child: Words(' ', heavy: true)),
                  ShrinkToFit(child: Words(name, heavy: true)),
                ],
              ),
            ),
            if (isChosen) LineIcon(AppIcon.check, size: 20, color: look.ink),
          ],
        ),
      ),
    );
  }
}

class _EmptyRow extends StatelessWidget {
  const _EmptyRow();

  @override
  Widget build(BuildContext context) =>
      _NameRow(picture: const IconTile(AppIcon.plus), name: ' ', isChosen: false, onTap: () {});
}
