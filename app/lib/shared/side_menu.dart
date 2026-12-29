import 'package:flutter/widgets.dart';

import '../lock/kept_on_phone.dart';
import '../lock/lock.dart';
import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/money_store.dart';
import '../settings/settings.dart';
import 'bottom_bar.dart';
import 'room.dart';
import 'small_parts.dart';
import 'tap_area.dart';

/// Takes the place of the bottom bar where there is room: the Add button, every part of the app, and Settings at the
/// bottom. A tablet always has the narrow menu. A computer has names, and the person can make it narrow.
class SideMenu extends StatefulWidget {
  const SideMenu({super.key, required this.current, required this.onTab, required this.onAdd});

  final AppTab current;
  final ValueChanged<AppTab> onTab;
  final VoidCallback onAdd;

  @override
  State<SideMenu> createState() => _SideMenuState();
}

class _SideMenuState extends State<SideMenu> {
  /// Kept on this device only, so a phone and a computer of the same person can each have their own.
  static const _narrowName = 'side_menu_narrow';

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final system = MediaQuery.paddingOf(context);
    final kept = LockScope.of(context).kept;
    final isComputer = Room.of(context) == Room.computer;
    final hasNames = isComputer && kept.read(_narrowName) == null;
    final money = MoneyScope.of(context).now;
    // The narrow menu centres everything at 46, and the menu with names puts its icons there too. So the
    // collapse button and the Settings circle stay where they are when the menu changes.
    final side = hasNames ? 16.0 : 8.0;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Container(
        width: (hasNames ? 236 : 92) + system.left,
        // The line at the right takes 1 of the space.
        padding: EdgeInsets.fromLTRB(side + system.left, system.top + 32, side - 1, system.bottom + 24),
        decoration: BoxDecoration(
          color: look.page,
          border: Border(right: BorderSide(color: look.line)),
        ),
        child: Column(
          crossAxisAlignment: hasNames ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
          children: [
            if (isComputer) ...[_top(look, kept, hasNames: hasNames), const SizedBox(height: 12)],
            _add(look, hasName: hasNames),
            SizedBox(height: hasNames ? 12 : 16),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: hasNames ? 0 : 4,
                  children: [
                    for (final tab in AppTab.values)
                      if (tab != AppTab.settings)
                        _place(look, tab, hasName: hasNames, count: tab == AppTab.inbox ? money.waitingInInbox : 0),
                  ],
                ),
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(top: 8),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: look.line)),
              ),
              child: _place(
                look,
                AppTab.settings,
                hasName: hasNames,
                count: 0,
                email: money.settings.signIns[SignIn.email],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The collapse button, and the name of the app beside it while there is room.
  Widget _top(Look look, KeptOnPhone kept, {required bool hasNames}) {
    final button = TapArea(
      onTap: () => setState(() => hasNames ? kept.write(_narrowName, 'yes') : kept.remove(_narrowName)),
      label: hasNames ? 'Collapse the menu' : 'Expand the menu',
      child: SizedBox(
        width: 44,
        height: 44,
        child: Center(child: LineIcon(AppIcon.panel, size: 22, color: look.ink)),
      ),
    );
    if (!hasNames) return button;
    return SizedBox(
      height: 44,
      child: Row(
        spacing: 4,
        children: [
          const SizedBox(width: 4),
          button,
          const Flexible(
            child: ShrinkToFit(child: Words('Sumbeam', size: WordSize.sheet, heavy: true)),
          ),
        ],
      ),
    );
  }

  /// One part of the app. Settings also shows the email the person signs in with, so they know which account is open.
  Widget _place(Look look, AppTab tab, {required bool hasName, required int count, String? email}) {
    final isCurrent = tab == widget.current;
    final color = isCurrent ? look.chosenTab.text : look.ink;
    final isSettings = tab == AppTab.settings;
    final iconSize = hasName ? 20.0 : 24.0;
    final icon = isSettings
        ? Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: look.box(look.tint, corner: 16),
            child: LineIcon(AppIcon.person, size: 18, color: look.ink, thickness: isCurrent ? 2.2 : 1.7),
          )
        : LineIcon(tab.icon, size: iconSize, color: color, thickness: isCurrent ? 2.2 : 1.7);
    final name = Words(tab.name, size: hasName ? WordSize.small : WordSize.body, heavy: isCurrent, color: color);
    return TapArea(
      onTap: () => widget.onTab(tab),
      label: [tab.name, if (count > 0) '$count waiting', ?email].join(', '),
      isChosen: isCurrent,
      // A row with a name is drawn 40 high, and the 2 above and below still answer a tap, so the tap area is 44.
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: hasName && !isSettings ? 2 : 0),
        child: Container(
          constraints: BoxConstraints(minHeight: isSettings ? 52 : (hasName ? 40 : 60)),
          padding: hasName ? EdgeInsets.only(left: isSettings ? 14 : 19, right: 12) : const EdgeInsets.all(4),
          decoration: isCurrent
              ? look.box(look.chosenTab.color)
              : BoxDecoration(borderRadius: BorderRadius.circular(look.corner)),
          child: hasName
              ? Row(
                  spacing: 12,
                  children: [
                    icon,
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          name,
                          if (email != null) Words(email, size: WordSize.small, color: look.quietInk),
                        ],
                      ),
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
                        if (!isSettings)
                          ShrinkToFit(
                            child: Words(tab.name, size: WordSize.small, heavy: isCurrent, color: color),
                          ),
                      ],
                    ),
                    if (count > 0) Positioned(top: 2, right: 4, child: CountBadge(count)),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _add(Look look, {required bool hasName}) {
    final plus = LineIcon(AppIcon.plus, size: hasName ? 18 : 26, color: look.main.text, thickness: 2);
    return TapArea(
      onTap: widget.onAdd,
      label: 'Add an entry',
      child: hasName
          ? Container(
              constraints: const BoxConstraints(minHeight: 44),
              decoration: look.box(look.main.color),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 8,
                children: [
                  plus,
                  Flexible(
                    child: Words('Add an entry', size: WordSize.small, heavy: true, color: look.main.text),
                  ),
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
