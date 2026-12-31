import 'package:material_ui/material_ui.dart';

import '../activity/activity_days.dart';
import '../inbox/inbox_screen.dart';
import '../months/months_page.dart';
import '../settings/settings_screen.dart';
import 'bottom_bar.dart';
import 'room.dart';
import 'small_window.dart';
import 'split_page.dart';

/// Opens a page above the current one. The bottom bar stays. From a list with room beside it, it opens there.
void openPage(BuildContext context, Widget page, {RouteSettings? settings}) {
  if (Beside.read(context) case final beside?) return beside.open(page);
  final route = Room.of(context).isWide
      ? instantRoute((_) => page)
      : MaterialPageRoute<void>(settings: settings, builder: (_) => page);
  Navigator.of(context).push(route);
}

/// Marks Settings, the Inbox and Months on a phone. They are not tabs, so the bottom bar fades out while one is open.
const notATab = RouteSettings(name: 'not a tab');

void openSettings(BuildContext context) => openPage(context, const SettingsScreen(), settings: notATab);

/// Opens a page that covers the bottom bar too, for typing something in. On a wide screen it is a small window.
void openFullPage(BuildContext context, Widget page) {
  if (Room.of(context).isWide) {
    openWindow(context, (_) => page);
  } else {
    Navigator.of(
      context,
      rootNavigator: true,
    ).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => page));
  }
}

/// The Inbox and Months have a place in the menu of a wide screen. On a phone they open like any other page.
void openInbox(BuildContext context) => Room.of(context).isWide
    ? TabScope.of(context).goTo(AppTab.inbox)
    : openPage(context, const InboxScreen(), settings: notATab);

void openMonths(BuildContext context) => Room.of(context).isWide
    ? TabScope.of(context).goTo(AppTab.months)
    : openPage(context, const MonthsPage(), settings: notATab);

/// Lets any page switch to another tab.
class TabScope extends InheritedWidget {
  const TabScope({super.key, required this.goTo, required super.child});

  /// The choice is for Activity: what it should show at first.
  final void Function(AppTab tab, {ActivityChoice activity}) goTo;

  static TabScope of(BuildContext context) => context.getInheritedWidgetOfExactType<TabScope>()!;

  @override
  bool updateShouldNotify(TabScope old) => false;
}
