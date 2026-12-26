import 'package:material_ui/material_ui.dart';

import '../activity/activity_days.dart';
import 'bottom_bar.dart';

/// Opens a page above the current one. The bottom bar stays.
void openPage(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

/// Opens a page that covers the bottom bar too, for typing something in.
void openFullPage(BuildContext context, Widget page) => Navigator.of(
  context,
  rootNavigator: true,
).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => page));

/// Lets any page switch to another tab.
class TabScope extends InheritedWidget {
  const TabScope({super.key, required this.goTo, required super.child});

  /// The choice is for Activity: what it should show at first.
  final void Function(AppTab tab, {ActivityChoice activity}) goTo;

  static TabScope of(BuildContext context) => context.getInheritedWidgetOfExactType<TabScope>()!;

  @override
  bool updateShouldNotify(TabScope old) => false;
}
