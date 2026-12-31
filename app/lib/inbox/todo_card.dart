import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/service_logo.dart';
import '../look/tone.dart';
import '../look/words.dart';
import '../shared/account_badge.dart';
import '../shared/account_icon.dart';
import '../shared/same_height.dart';
import '../shared/small_button.dart';
import '../shared/small_parts.dart';
import '../shared/tap_area.dart';
import '../shared/tick_box.dart';

/// One thing to do in the Inbox: what it is about, on which account, how much, and two or three buttons.
class TodoCard extends StatelessWidget {
  const TodoCard({
    super.key,
    required this.icon,
    this.logo,
    this.tone = Tone.nothing,
    required this.title,
    this.account,
    this.detail = '',
    this.amount = '',
    this.done,
    this.isOpen = false,
    required this.openLabel,
    required this.onOpen,
    required this.buttons,
    this.onUndo,
    this.onLabel,
    this.isChosen,
    this.onChoose,
  });

  final AppIcon icon;

  /// In the place of [icon], when the card is about one service.
  final ServiceLogo? logo;

  /// The colour of [icon] and [amount].
  final Tone tone;
  final String title;

  /// Shown first under the title, with its logo.
  final String? account;

  /// Mostly the day.
  final String detail;
  final String amount;

  /// What was decided. It takes the place of everything else, so the cards below don't move.
  final String? done;

  /// Whether what is behind it is open beside the list.
  final bool isOpen;

  /// What a tap on the words does, for screen readers.
  final String openLabel;
  final VoidCallback onOpen;
  final List<TodoButton> buttons;
  final VoidCallback? onUndo;

  /// Null when there is no entry a label could go on.
  final VoidCallback? onLabel;

  /// Whether it is ticked while several are chosen. Null when nothing is being chosen, or it can't be.
  final bool? isChosen;
  final VoidCallback? onChoose;

  @override
  Widget build(BuildContext context) {
    final isChosen = this.isChosen;
    // The decision sits in the middle of the room the card kept.
    final card = SameHeight(
      index: done == null ? 0 : 1,
      alignment: AlignmentDirectional.centerStart,
      children: [_todo(context), if (done != null) _done(context)],
    );
    return ListCard(
      isOpen: isOpen,
      children: [
        if (isChosen == null)
          card
        else
          TapArea(
            onTap: onChoose!,
            label: [title, ?account, detail, amount].where((part) => part.isNotEmpty).join(', '),
            isChosen: isChosen,
            child: IgnorePointer(child: ExcludeSemantics(child: card)),
          ),
      ],
    );
  }

  Widget _todo(BuildContext context) {
    final look = Look.of(context);
    final isLarge = hasLargeText(context);
    final sum = ShrinkToFit(
      child: Words(amount, size: WordSize.heading, heavy: true, color: tone.text(look)),
    );
    final quiet = SmallText(detail, color: look.quietInk);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TapArea(
          onTap: onOpen,
          label: [title, ?account, detail, amount, openLabel].where((part) => part.isNotEmpty).join(', '),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 62),
            child: Row(
              spacing: 10,
              children: [
                // The tick takes the icon's place, so nothing moves when choosing starts.
                if (isChosen case final isChosen?)
                  SizedBox(width: 40, child: TickBox(isChosen))
                else if (logo case final logo?)
                  ServiceTile(logo, size: 40, isRound: true)
                else
                  RoundIcon(icon, tone.soft(look)),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      if (isLarge)
                        Text(title, style: wordsStyle(context, WordSize.body, heavy: true))
                      else
                        Words(title, heavy: true),
                      if (account case final account? when isLarge) ...[
                        AccountBadge(account),
                        if (detail.isNotEmpty) quiet,
                      ] else if (account case final account?)
                        Row(
                          spacing: 7,
                          children: [
                            Flexible(flex: 5, child: AccountBadge(account)),
                            Flexible(
                              flex: 3,
                              child: Words(detail, size: WordSize.small, color: look.quietInk),
                            ),
                          ],
                        )
                      else if (detail.isNotEmpty)
                        quiet,
                      if (isLarge && amount.isNotEmpty) sum,
                    ],
                  ),
                ),
                if (!isLarge && amount.isNotEmpty) sum,
              ],
            ),
          ),
        ),
        const SizedBox(height: 2),
        // While choosing, the card is a row, and the answers are in the bar below.
        Visibility.maintain(
          visible: isChosen == null,
          child: isLarge
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: buttons)
              : Row(spacing: 6, children: [for (final button in buttons) Expanded(child: button)]),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _done(BuildContext context) {
    final look = Look.of(context);
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            done!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: wordsStyle(context, WordSize.body, heavy: true),
          ),
        ),
        Words(title, size: WordSize.small, color: look.quietInk),
      ],
    );
    final buttons = [
      if (onLabel case final onLabel?) SquareButton(icon: AppIcon.tag, label: 'Add a label', onTap: onLabel),
      SmallButton('Undo', onTap: onUndo!),
    ];
    final what = Row(
      spacing: 10,
      children: [
        RoundIcon(AppIcon.check, look.main),
        Expanded(child: words),
        if (!hasLargeText(context)) ...buttons,
      ],
    );
    return hasLargeText(context)
        ? Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              what,
              Row(spacing: 10, children: buttons),
            ],
          )
        : what;
  }
}

/// A button with an icon and a word or two, in the colour of what it changes.
class TodoButton extends StatelessWidget {
  const TodoButton(this.name, {super.key, required this.icon, this.tone = Tone.nothing, required this.onTap});

  final String name;
  final AppIcon icon;
  final Tone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final fill = tone.soft(look);
    return TapArea(
      onTap: onTap,
      label: name,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        alignment: Alignment.center,
        decoration: look.box(fill.color),
        child: ShrinkToFit(
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              LineIcon(icon, size: 18, color: fill.text, thickness: 2.2),
              Words(name, heavy: true, color: fill.text),
            ],
          ),
        ),
      ),
    );
  }
}
