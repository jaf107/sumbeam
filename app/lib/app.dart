import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'accounts/accounts_screen.dart';
import 'activity/activity_days.dart';
import 'activity/activity_screen.dart';
import 'entries/add_entry.dart';
import 'home/home_screen.dart';
import 'inbox/inbox_screen.dart';
import 'accounts/card_photos.dart';
import 'backup/last_backup.dart';
import 'lock/kept_on_phone.dart';
import 'lock/lock.dart';
import 'lock/lock_screen.dart';
import 'local/on_device.dart';
import 'sync/add_device.dart';
import 'sync/hand_over.dart';
import 'sync/new_device_page.dart';
import 'look/look.dart';
import 'look/looks.dart';
import 'money/days.dart';
import 'money/money_store.dart';
import 'money/my_money.dart';
import 'months/months_page.dart';
import 'notify/ask_reminders.dart';
import 'notify/keep_reminders.dart';
import 'notify/phone_reminders.dart';
import 'server/server.dart';
import 'server/server_scope.dart';
import 'settings/account_page.dart';
import 'settings/settings.dart';
import 'settings/settings_screen.dart';
import 'setup/device_kind.dart';
import 'setup/opening_page.dart';
import 'setup/setup_flow.dart';
import 'setup/setup_memory.dart';
import 'setup/setup_step.dart';
import 'shared/bottom_bar.dart';
import 'shared/notice_bar.dart';
import 'shared/open_page.dart';
import 'shared/page_frame.dart';
import 'shared/room.dart';
import 'shared/side_menu.dart';
import 'shared/swipe_back.dart';
import 'shared/split_page.dart';

/// The whole app: holds the money, picks light or dark, then shows the setup or the tabs.
class SumbeamApp extends StatefulWidget {
  const SumbeamApp({
    super.key,
    required this.server,
    this.data,
    this.lock,
    this.kept,
    this.device = DeviceKind.iphoneIcon,
    this.addRequest,
    this.reminders,
  });

  final Server server;

  /// The money of someone who is signed in already. Without it, the setup comes first.
  final MyMoney? data;
  final Lock? lock;

  /// What this phone remembers. Without it, everything is forgotten when Sumbeam closes.
  final KeptOnPhone? kept;

  /// Decides which steps the setup has.
  final DeviceKind device;

  /// A new device's QR code that this phone's camera opened Sumbeam with.
  final AddRequest? addRequest;

  /// Null on the web and in tests, where nothing is planned.
  final PhoneReminders? reminders;

  @override
  State<SumbeamApp> createState() => _SumbeamAppState();
}

class _SumbeamAppState extends State<SumbeamApp> {
  late final _store = MoneyStore(widget.data ?? _newMoney);
  late final _kept = widget.kept ?? KeptWhileOpen();
  late final _lock = widget.lock ?? Lock(_kept);
  late final _setup = SetupMemory(_kept);
  late final _photos = CardPhotos(_kept);
  late final AppLifecycleListener _comesAndGoes;
  KeepReminders? _reminders;
  final _pages = GlobalKey<NavigatorState>();

  /// Whether the setup is behind the person, so the tabs are shown.
  late bool _isSignedIn = widget.data != null;

  /// Asked once, the first time the tabs show.
  late AddRequest? _addRequest = widget.addRequest;

  /// Signed in on this phone before, so the money only has to be loaded.
  late bool _isOpening =
      widget.data == null && (widget.server.isSignedIn || widget.server.isGuest) && !widget.server.isBackFromSignIn;
  late var _start = (step: widget.server.isBackFromSignIn ? _setup.signInPage : SetupStep.welcome, isBack: false);
  String? _signedOutBecause;
  DateTime? _leftAt;

  static MyMoney get _newMoney {
    final now = DateTime.now();
    return MyMoney.forNewPerson(day(now.year, now.month, now.day));
  }

  @override
  void initState() {
    super.initState();
    widget.server.follow(_store, onSignInEnded: (because) => _signedOut(because: because));
    _comesAndGoes = AppLifecycleListener(onHide: () => _leftAt = DateTime.now(), onShow: _lockIfAway);
    if (widget.reminders case final phone?) _reminders = KeepReminders(_store, phone, _kept);
  }

  @override
  void dispose() {
    _comesAndGoes.dispose();
    _reminders?.dispose();
    _store.dispose();
    super.dispose();
  }

  /// A minute is enough to copy an SMS or a code without typing the passcode again.
  void _lockIfAway() {
    final left = _leftAt;
    if (!_isSignedIn || left == null || DateTime.now().difference(left) <= const Duration(minutes: 1)) return;
    _lock.close();
    unawaited(_catchUp());
  }

  /// The money of someone who was signed in already is there. They may still be in the middle of the setup.
  void _opened(GmailAnswer? gmail, String? connected) {
    final next = _setup.resume(gmail);
    if (next == null) _setup.forget();
    setState(() {
      _isOpening = false;
      _isSignedIn = next == null;
      if (next != null) _start = next;
    });
    // Someone whose accounts are there already only connected it again.
    final isNew = !_start.isBack && !_store.now.accounts.any((account) => account.isFromMessages);
    if (gmail == GmailAnswer.allowed && isNew) _gmailConnected();
    if (!_isSignedIn) return;
    unawaited(_catchUp());
    if (connected != null) _store.say(connected);
    if (gmail == GmailAnswer.allowed) _store.say('Gmail is connected');
    if (gmail == GmailAnswer.refused) _store.say('Gmail isn’t connected. Google didn’t get your permission.');
  }

  void _setupDone() {
    _setup.forget();
    setState(() => _isSignedIn = true);
    unawaited(_catchUp());
  }

  void _gmailConnected() {
    setState(_setup.readingStarted);
    unawaited(_catchUp());
  }

  Future<void> _catchUp() async {
    final isFirst = _setup.isReadingFirstEmails;
    if (await widget.server.catchUp(isFirst: isFirst) && isFirst) _setup.readingDone();
  }

  /// For someone who goes back in the setup to use another account.
  Future<void> _otherAccount() async {
    await widget.server.signOut();
    _store.show(_newMoney);
    _setup
      ..forget()
      ..readingDone();
  }

  /// Takes everything off this phone and goes back to the start.
  void _signedOut({String? because}) {
    _pages.currentState?.popUntil((page) => page.isFirst);
    _store.show(_newMoney);
    setState(() {
      _isOpening = false;
      _isSignedIn = false;
      _start = (step: because == null ? SetupStep.welcome : SetupStep.signIn, isBack: false);
      _signedOutBecause = because;
    });
    _lock.forget();
    forgetBackups(_kept);
    _setup
      ..forget()
      ..readingDone();
  }

  /// The entries leave the screen first, so they are gone even without internet.
  Future<void> _tooManyTries() async {
    _signedOut(because: 'That was five wrong passcodes. Your entries are safe.');
    try {
      await widget.server.signOut(evenIfUnsaved: true);
    } on ServerProblem {
      // This phone has already forgotten the person.
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Sumbeam',
    debugShowCheckedModeBanner: false,
    navigatorKey: _pages,
    theme: ThemeData(
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {...const PageTransitionsTheme().builders, TargetPlatform.iOS: const SwipeBackAnywhere()},
      ),
    ),
    // The builder sits above every page, so all of them get the same look and the same money.
    builder: (context, page) {
      final phoneIsDark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
      return ServerScope(
        server: widget.server,
        onSignedOut: _signedOut,
        child: LockScope(
          lock: _lock,
          child: CardPhotosScope(
            photos: _photos,
            child: MoneyScope(
              store: _store,
              // Draws again after a change, because the change may be a new theme.
              child: ListenableBuilder(
                listenable: Listenable.merge([_store, _lock]),
                child: page,
                builder: (_, page) => LookScope(
                  look: _look(_store.now.settings, phoneIsDark: phoneIsDark),
                  child: RoomScope(
                    // The setup is one page at a time, however wide the window is.
                    room: _isSignedIn ? Room.forWindow(MediaQuery.sizeOf(context)) : Room.phone,
                    isComputer: widget.device == DeviceKind.computer,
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
            ),
          ),
        ),
      );
    },
    home: _isOpening
        ? OpeningPage(
            isSetUp: !_setup.isUnfinished,
            onOpen: _opened,
            onSignInEnded: (because) => _signedOut(because: because),
          )
        : _isSignedIn
        ? _Tabs(addRequest: _addRequest, onAsked: () => _addRequest = null, reminders: _reminders)
        : SetupFlow(
            // A new key starts the setup from the beginning after signing out.
            key: ValueKey(_signedOutBecause),
            device: widget.device,
            start: _start.step,
            isBack: _start.isBack,
            isReading: _setup.isReadingFirstEmails,
            emailStart: _setup.emailStart,
            onEmailStart: (start) => _setup.emailStart = start,
            onStep: _setup.remember,
            reason: _signedOutBecause,
            onGmailConnected: _gmailConnected,
            onOtherAccount: _otherAccount,
            onDone: _setupDone,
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

/// The bottom bar or the menu, and a navigator of its own. That is why the bar stays when a page opens.
class _Tabs extends StatefulWidget {
  const _Tabs({this.addRequest, required this.onAsked, this.reminders});

  final AddRequest? addRequest;
  final VoidCallback onAsked;
  final KeepReminders? reminders;

  @override
  State<_Tabs> createState() => _TabsState();
}

class _TabsState extends State<_Tabs> {
  final _pages = GlobalKey<NavigatorState>();
  final _notATab = NotATabWatch();
  AppTab _tab = AppTab.home;
  Room _room = Room.phone;

  @override
  void initState() {
    super.initState();
    if (onDevice) WidgetsBinding.instance.addPostFrameCallback((_) => _addDevices());
    if (widget.reminders case final reminders? when reminders.shouldAsk && widget.addRequest == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => askForReminders(_pages.currentContext!, reminders));
    }
  }

  /// This phone's camera opened Sumbeam with a new device's QR code, or this is the new device of someone who syncs
  /// already.
  Future<void> _addDevices() async {
    final page = _pages.currentContext;
    if (page == null) return;
    if (widget.addRequest case final request?) {
      widget.onAsked();
      return askToAddDevice(page, request);
    }
    final needsAdding = await ServerScope.of(context).needsAdding().catchError((_) => false);
    if (needsAdding && page.mounted) openNewDevicePage(page);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final room = Room.of(context);
    final becameNarrow = _room.isWide && !room.isWide;
    _room = room;
    // The bottom bar has no Inbox, Months or Settings. They become pages above Home, with a way back.
    if (becameNarrow && !AppTab.inBar.contains(_tab)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_room.isWide) _goTo(_tab);
      });
    }
  }

  void _goTo(AppTab tab, {ActivityChoice activity = const ActivityChoice()}) {
    MoneyScope.read(context).clearNotice();
    final isInMenu = _room.isWide || AppTab.inBar.contains(tab);
    final shown = isInMenu ? tab : AppTab.home;
    setState(() => _tab = shown);
    // The new tab replaces every page that is open.
    _pages.currentState!.pushAndRemoveUntil(_pageFor(shown, activity), (_) => false);
    if (!isInMenu) openPage(_pages.currentContext!, _screenFor(tab, activity), settings: notATab);
  }

  /// Tabs switch at once. Only pages opened from them slide in.
  Route<void> _pageFor(AppTab tab, ActivityChoice activity) {
    final screen = _screenFor(tab, activity);
    return instantRoute(
      (context) => TopPage(
        child: PageFrame(
          width: Room.of(context).isWide ? double.infinity : 480,
          child: switch (tab) {
            AppTab.home || AppTab.months => screen,
            AppTab.inbox => SplitPage(list: screen, first: InboxScreen.firstOf),
            AppTab.settings => SplitPage(
              list: screen,
              // A guest has no account to show.
              first: (_) => ServerScope.of(context).isGuest ? null : const AccountSettingsPage(),
            ),
            AppTab.activity => SplitPage(list: screen, first: (money) => ActivityScreen.firstOf(money, activity)),
            AppTab.accounts => SplitPage(list: screen, first: AccountsScreen.firstOf),
          },
        ),
      ),
    );
  }

  Widget _screenFor(AppTab tab, ActivityChoice activity) => switch (tab) {
    AppTab.home => const HomeScreen(),
    AppTab.activity => ActivityScreen(start: activity),
    AppTab.accounts => const AccountsScreen(),
    AppTab.months => const MonthsPage(),
    AppTab.inbox => const InboxScreen(),
    AppTab.settings => const SettingsScreen(),
  };

  void _add() => openFullPage(context, const AddEntry());

  @override
  void dispose() {
    _notATab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      TabScope(goTo: _goTo, child: Room.of(context).isWide ? _wide(context) : _phone(context));

  // Android's back button closes the page above the tab before it leaves the app.
  Widget get _navigator => NavigatorPopHandler(
    onPopWithResult: (_) => _pages.currentState!.maybePop(),
    child: Navigator(
      key: _pages,
      observers: [_notATab],
      onGenerateRoute: (_) => _pageFor(AppTab.home, const ActivityChoice()),
    ),
  );

  Widget _wide(BuildContext context) => Stack(
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SideMenu(current: _tab, onTab: _goTo, onAdd: _add),
          Expanded(child: PagesBeside(child: _navigator)),
        ],
      ),
      Positioned(
        left: 16,
        right: 16,
        bottom: MediaQuery.paddingOf(context).bottom + 28,
        child: Center(
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: const NoticeBar()),
        ),
      ),
    ],
  );

  Widget _phone(BuildContext context) => Stack(
    children: [
      _navigator,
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
                  _notATab.fade(BottomBar(current: _tab, onTab: _goTo, onAdd: _add)),
                ],
              ),
            ),
          ),
        ),
      ),
    ],
  );
}
