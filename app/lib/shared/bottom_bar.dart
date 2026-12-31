import 'dart:math';
import 'dart:ui';

import 'package:flutter/widgets.dart';

import 'open_page.dart' show notATab;

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import 'room.dart';
import 'small_window.dart';
import 'tap_area.dart';

enum AppTab {
  home('Home', AppIcon.home),
  activity('Activity', AppIcon.list),
  accounts('Accounts', AppIcon.wallet),
  months('Months', AppIcon.chart),
  inbox('Inbox', AppIcon.inbox),
  settings('Settings', AppIcon.gear);

  const AppTab(this.name, this.icon);

  final String name;
  final AppIcon icon;

  /// The bottom bar has room for three. A phone opens the others from buttons on those.
  static const inBar = [home, activity, accounts];
}

/// The bar that floats over every tab, with the round Add button beside it.
class BottomBar extends StatelessWidget {
  const BottomBar({super.key, required this.current, required this.onTab, required this.onAdd});

  static const height = 62.0;

  final AppTab current;
  final ValueChanged<AppTab> onTab;
  final VoidCallback onAdd;

  /// An iPhone's home line may sit under the bar. Android's buttons must stay clear of it.
  static double spaceBelow(BuildContext context) {
    final system = MediaQuery.paddingOf(context).bottom;
    return system <= 34 ? 22 : system + 8;
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final round = BorderRadius.circular(height / 2);
    final tabs = Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: look.bar,
        borderRadius: round,
        border: look.outline == null
            ? Border.all(color: const Color(0xffffffff).withValues(alpha: look.isDark ? 0.1 : 0.75))
            : Border.all(color: look.outline!, width: 2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [for (final tab in AppTab.inBar) Expanded(child: _tab(look, tab))],
      ),
    );

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(borderRadius: round, boxShadow: look.barShadows),
              child: look.barIsGlass
                  ? ClipRRect(
                      borderRadius: round,
                      child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14), child: tabs),
                    )
                  : tabs,
            ),
          ),
          TapArea(
            onTap: onAdd,
            label: 'Add an entry',
            child: Container(
              width: height,
              height: height,
              alignment: Alignment.center,
              decoration: look.box(look.main.color, corner: height / 2).copyWith(boxShadow: look.addShadows),
              child: LineIcon(AppIcon.plus, size: 26, color: look.main.text, thickness: 2),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tab(Look look, AppTab tab) {
    final isCurrent = tab == current;
    final color = isCurrent ? look.chosenTab.text : look.ink;
    return TapArea(
      onTap: () => onTab(tab),
      label: tab.name,
      isChosen: isCurrent,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isCurrent ? look.chosenTab.color : null,
          borderRadius: BorderRadius.circular(27),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 1,
          children: [
            LineIcon(tab.icon, size: 24, color: color, thickness: isCurrent ? 2.2 : 1.7),
            Words(tab.name, size: WordSize.small, heavy: isCurrent, color: color),
          ],
        ),
      ),
    );
  }
}

/// Knows when Settings, the Inbox or Months is open on a phone, so the bar can fade out under it.
class NotATabWatch extends NavigatorObserver with ChangeNotifier {
  ModalRoute<dynamic>? open;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route.settings.name != notATab.name || route is! ModalRoute || open != null) return;
    open = route;
    // The bar is back once the page has slid away, or when a back swipe is let go halfway.
    route.animation!.addStatusListener((status) {
      if (status.isDismissed) _close(route);
    });
    notifyListeners();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _close(route);

  void _close(Route<dynamic> route) {
    if (route != open) return;
    open = null;
    notifyListeners();
  }

  /// The bar fades with the page's slide and keeps its place, so a notice above it never moves.
  Widget fade(Widget bar) => ListenableBuilder(
    listenable: this,
    builder: (_, _) => switch (open) {
      null => bar,
      final page => IgnorePointer(
        child: ExcludeSemantics(
          child: FadeTransition(opacity: ReverseAnimation(page.animation!), child: bar),
        ),
      ),
    },
  );
}

/// The space at the top of a page, below the clock and the camera.
double pageTop(BuildContext context) {
  final system = MediaQuery.paddingOf(context).top;
  if (InWindow.of(context)) return 32;
  return Room.of(context).isWide ? system + 44 : max(20, system + 11);
}

/// The space at the end of a page, so its last line can scroll clear of the bar, or of a notice on a wide screen.
double pageBottom(BuildContext context) => Room.of(context).isWide
    ? MediaQuery.paddingOf(context).bottom + 96
    : BottomBar.spaceBelow(context) + BottomBar.height + 36;
