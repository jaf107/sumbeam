import 'package:material_ui/material_ui.dart';

import 'accounts/accounts_screen.dart';
import 'activity/activity_days.dart';
import 'activity/activity_screen.dart';
import 'entries/add_entry.dart';
import 'home/home_screen.dart';
import 'lock/kept_on_phone.dart';
import 'lock/lock.dart';
import 'lock/lock_screen.dart';
import 'look/look.dart';
import 'look/looks.dart';
import 'money/days.dart';
import 'money/money_store.dart';
import 'money/my_money.dart';
import 'server/server.dart';
import 'server/server_scope.dart';
import 'settings/settings.dart';
import 'setup/device_kind.dart';
import 'setup/setup_flow.dart';
import 'setup/setup_step.dart';
import 'shared/bottom_bar.dart';
import 'shared/notice_bar.dart';
import 'shared/open_page.dart';
import 'shared/page_frame.dart';

/// The whole app: holds the money, picks light or dark, then shows the setup or the tabs.
class SumbeamApp extends StatefulWidget {
  const SumbeamApp({super.key, required this.server, this.data, this.lock, this.device = DeviceKind.iphoneIcon});

  final Server server;

  /// The money of someone who is signed in already. Without it, the setup comes first.
  final MyMoney? data;
  final Lock? lock;

  /// Decides which steps the setup has.
  final DeviceKind device;

  @override
  State<SumbeamApp> createState() => _SumbeamAppState();
}

class _SumbeamAppState extends State<SumbeamApp> {
  late final _store = MoneyStore(widget.data ?? _newMoney);
  late final _lock = widget.lock ?? Lock(KeptWhileOpen());
  late final AppLifecycleListener _comesAndGoes;
  final _pages = GlobalKey<NavigatorState>();

  late bool _isSignedIn = widget.data != null;
  String? _signedOutBecause;
  DateTime? _leftAt;

  static MyMoney get _newMoney {
    final now = DateTime.now();
    return MyMoney.forNewPerson(day(now.year, now.month, now.day));
  }

  @override
  void initState() {
    super.initState();
    _comesAndGoes = AppLifecycleListener(onHide: () => _leftAt = DateTime.now(), onShow: _lockIfAway);
  }

  @override
  void dispose() {
    _comesAndGoes.dispose();
    _store.dispose();
    super.dispose();
  }

  /// A minute is enough to copy an SMS or a code without typing the passcode again.
  void _lockIfAway() {
    final left = _leftAt;
    if (_isSignedIn && left != null && DateTime.now().difference(left) > const Duration(minutes: 1)) _lock.close();
  }

  /// Takes everything off this phone and goes back to the start.
  void _signedOut({String? because}) {
    _pages.currentState?.popUntil((page) => page.isFirst);
    _store.change(_newMoney);
    setState(() {
      _isSignedIn = false;
      _signedOutBecause = because;
    });
    _lock.forget();
  }

  /// The entries leave the screen first, so they are gone even without internet.
  Future<void> _tooManyTries() async {
    _signedOut(because: 'That was five wrong passcodes. Your entries are safe.');
    try {
      await widget.server.signOut();
    } on ServerProblem {
      // This phone has already forgotten the person.
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Sumbeam',
    debugShowCheckedModeBanner: false,
    navigatorKey: _pages,
    // The builder sits above every page, so all of them get the same look and the same money.
    builder: (context, page) {
      final phoneIsDark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
      return ServerScope(
        server: widget.server,
        onSignedOut: _signedOut,
        child: MoneyScope(
          store: _store,
          // Draws again after a change, because the change may be a new theme.
          child: ListenableBuilder(
            listenable: Listenable.merge([_store, _lock]),
            child: page,
            builder: (_, page) => LookScope(
              look: _look(_store.now.settings, phoneIsDark: phoneIsDark),
              child: Stack(
                children: [
                  // Behind the lock nothing is drawn or read out, but the open page stays as it was.
                  Offstage(
                    offstage: _lock.isLocked,
                    child: ExcludeFocus(excluding: _lock.isLocked, child: page!),
                  ),
                  if (_lock.isLocked) LockScreen(lock: _lock, onTooMany: _tooManyTries),
                ],
              ),
            ),
          ),
        ),
      );
    },
    home: _isSignedIn
        ? const _Tabs()
        : SetupFlow(
            // A new key starts the setup from the beginning after signing out.
            key: ValueKey(_signedOutBecause),
            device: widget.device,
            start: _signedOutBecause == null ? SetupStep.welcome : SetupStep.signIn,
            reason: _signedOutBecause,
            onPasscode: _lock.choose,
            onDone: () => setState(() => _isSignedIn = true),
          ),
  );

  Look _look(Settings settings, {required bool phoneIsDark}) => lookFor(
    settings.look,
    dark: switch (settings.lightOrDark) {
      LightOrDark.phone => phoneIsDark,
      LightOrDark.light => false,
      LightOrDark.dark => true,
    },
    own: settings.ownColours[settings.look],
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
                    BottomBar(current: _tab, onTab: _goTo, onAdd: () => openFullPage(context, const AddEntry())),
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
