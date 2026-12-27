import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/money_store.dart';
import 'bottom_bar.dart';
import 'room.dart';
import 'small_parts.dart';
import 'tap_area.dart';

/// Takes the place of the bottom bar where there is room: the Add button, and every part of the app.
class SideMenu extends StatelessWidget {
  const SideMenu({super.key, required this.current, required this.onTab, required this.onAdd});

  final AppTab current;
  final ValueChanged<AppTab> onTab;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final system = MediaQuery.paddingOf(context);
    final hasNames = Room.of(context) == Room.computer;
    final waiting = MoneyScope.of(context).now.waitingInInbox;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Container(
        width: (hasNames ? 236 : 92) + system.left,
        padding: EdgeInsets.fromLTRB(
          (hasNames ? 16 : 8) + system.left,
          system.top + 32,
          hasNames ? 16 : 8,
          system.bottom + 24,
        ),
        decoration: BoxDecoration(
          color: look.page,
          border: Border(right: BorderSide(color: look.line)),
        ),
        child: Column(
          crossAxisAlignment: hasNames ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
          children: [
            if (hasNames)
              const Padding(
                padding: EdgeInsets.fromLTRB(12, 0, 12, 20),
                child: Words('Sumbeam', size: WordSize.sheet, heavy: true),
              ),
            _add(look, hasName: hasNames),
            const SizedBox(height: 16),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 4,
                  children: [
                    for (final tab in AppTab.values)
                      _place(look, tab, hasName: hasNames, count: tab == AppTab.inbox ? waiting : 0),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _place(Look look, AppTab tab, {required bool hasName, required int count}) {
    final isCurrent = tab == current;
    final color = isCurrent ? look.chosenTab.text : look.ink;
    final icon = LineIcon(tab.icon, size: hasName ? 22 : 24, color: color, thickness: isCurrent ? 2.2 : 1.7);
    return TapArea(
      onTap: () => onTab(tab),
      label: count == 0 ? tab.name : '${tab.name}, $count waiting',
      isChosen: isCurrent,
      child: Container(
        constraints: BoxConstraints(minHeight: hasName ? 44 : 60),
        padding: EdgeInsets.symmetric(horizontal: hasName ? 12 : 4),
        decoration: isCurrent
            ? look.box(look.chosenTab.color)
            : BoxDecoration(borderRadius: BorderRadius.circular(look.corner)),
        child: hasName
            ? Row(
                spacing: 12,
                children: [
                  icon,
                  Expanded(
                    child: Words(tab.name, heavy: isCurrent, color: color),
                  ),
                  if (count > 0) CountBadge(count),
                ],
              )
            : Stack(
                alignment: Alignment.center,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 2,
                    children: [
                      icon,
                      ShrinkToFit(
                        child: Words(tab.name, size: WordSize.small, heavy: isCurrent, color: color),
                      ),
                    ],
                  ),
                  if (count > 0) Positioned(top: 2, right: 4, child: CountBadge(count)),
                ],
              ),
      ),
    );
  }

  Widget _add(Look look, {required bool hasName}) {
    final plus = LineIcon(AppIcon.plus, size: hasName ? 20 : 26, color: look.main.text, thickness: 2);
    return TapArea(
      onTap: onAdd,
      label: 'Add an entry',
      child: hasName
          ? Container(
              constraints: const BoxConstraints(minHeight: 48),
              decoration: look.box(look.main.color),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 8,
                children: [
                  plus,
                  Flexible(child: Words('Add an entry', heavy: true, color: look.main.text)),
                ],
              ),
            )
          : Container(
              width: 60,
              height: 60,
              alignment: Alignment.center,
              decoration: look.box(look.main.color, corner: 30),
              child: plus,
            ),
    );
  }
}
