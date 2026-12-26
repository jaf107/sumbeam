import 'package:material_ui/material_ui.dart';

import 'accounts/accounts_screen.dart';
import 'activity/activity_days.dart';
import 'activity/activity_screen.dart';
import 'home/home_screen.dart';
import 'look/look.dart';
import 'look/looks.dart';
import 'money/money_store.dart';
import 'money/my_money.dart';
import 'shared/bottom_bar.dart';
import 'shared/not_built_yet.dart';
import 'shared/notice_bar.dart';
import 'shared/open_page.dart';
import 'shared/page_frame.dart';

/// The whole app: holds the money, picks light or dark, then shows the tabs.
class SumbeamApp extends StatefulWidget {
  const SumbeamApp({super.key, required this.data, this.look = LookName.sumbeam, this.dark});

  /// The money to start with.
  final MyMoney data;
  final LookName look;

  /// Follows the phone's own setting when left out.
  final bool? dark;

  @override
  State<SumbeamApp> createState() => _SumbeamAppState();
}

class _SumbeamAppState extends State<SumbeamApp> {
  late final _store = MoneyStore(widget.data);

  @override
  void dispose() {
    _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Sumbeam',
    debugShowCheckedModeBanner: false,
    // The builder sits above every page, so all of them get the same look and the same money.
    builder: (context, page) {
      final dark = widget.dark ?? MediaQuery.platformBrightnessOf(context) == Brightness.dark;
      return LookScope(
        look: lookFor(widget.look, dark: dark),
        child: MoneyScope(store: _store, child: page!),
      );
    },
    home: const _Tabs(),
  );
}

/// The bottom bar, and above it a navigator of its own. That is why the bar stays when a page opens.
class _Tabs extends StatefulWidget {
  const _Tabs();

  @override
  State<_Tabs> createState() => _TabsState();
}

class _TabsState extends State<_Tabs> {
  final _pages = GlobalKey<NavigatorState>();
  AppTab _tab = AppTab.home;

  void _goTo(AppTab tab, {ActivityChoice activity = const ActivityChoice()}) {
    MoneyScope.read(context).clearNotice();
    setState(() => _tab = tab);
    // The new tab replaces every page that is open.
    _pages.currentState!.pushAndRemoveUntil(_pageFor(tab, activity), (_) => false);
  }

  /// Tabs switch at once. Only pages opened from them slide in.
  Route<void> _pageFor(AppTab tab, ActivityChoice activity) => PageRouteBuilder(
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (_, _, _) => PageFrame(
      child: switch (tab) {
        AppTab.home => const HomeScreen(),
        AppTab.activity => ActivityScreen(start: activity),
        AppTab.accounts => const AccountsScreen(),
      },
    ),
  );

  @override
  Widget build(BuildContext context) => TabScope(
    goTo: _goTo,
    child: Stack(
      children: [
        // Android's back button closes the page above the tab before it leaves the app.
        NavigatorPopHandler(
          onPopWithResult: (_) => _pages.currentState!.maybePop(),
          child: Navigator(key: _pages, onGenerateRoute: (_) => _pageFor(AppTab.home, const ActivityChoice())),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: BottomBar.spaceBelow(context),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 12,
                  children: [
                    const NoticeBar(),
                    BottomBar(
                      current: _tab,
                      onTab: _goTo,
                      onAdd: () => openFullPage(context, const NotBuiltYet('Add an entry')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
