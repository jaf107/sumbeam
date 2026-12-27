import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/money_store.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../shared/account_icon.dart';
import '../shared/choice_sheet.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import 'add_email.dart';
import 'settings.dart';

/// Connects or removes a way to sign in. The email stays, so the account can't be lost.
class SignInPage extends StatefulWidget {
  const SignInPage({super.key});

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  /// The ways that work today. One that is connected is always shown.
  Set<SignIn> _ways = const {SignIn.email};
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _findWays();
  }

  Future<void> _findWays() async {
    final ways = await ServerScope.of(context).waysIn();
    if (mounted) setState(() => _ways = ways);
  }

  @override
  Widget build(BuildContext context) {
    final signIns = MoneyScope.of(context).now.settings.signIns;
    final shown = [
      for (final way in SignIn.values)
        if (_ways.contains(way) || signIns.containsKey(way)) way,
    ];
    return DetailPage(
      title: 'How you sign in',
      subtitle: 'Each of these opens this same account.',
      children: [
        ListCard(
          children: [
            for (final way in shown)
              ListRow(
                icon: way == SignIn.email ? AppIcon.mail : AppIcon.person,
                picture: switch (way.logo) {
                  final logo? => ServiceTile(logo),
                  null => null,
                },
                name: way.name,
                detail: switch (signIns[way]) {
                  null => 'Not connected',
                  '' => 'Connected',
                  final address => address,
                },
                amount: signIns.containsKey(way) ? '' : 'Connect',
                hasLine: way != shown.first,
                hasArrow: true,
                onTap: () => signIns.containsKey(way) ? _askToRemove(context, way) : _askToConnect(context, way),
              ),
          ],
        ),
        if (shown.contains(SignIn.google))
          Paragraph(
            'Signing in with Google doesn’t let Sumbeam read your Gmail. That’s a separate choice, under Gmail in '
            'Settings.',
            color: Look.of(context).quietInk,
          ),
      ],
    );
  }

  /// The others that are connected, such as "Apple or your email".
  String _others(BuildContext context, SignIn way) => [
    for (final other in MoneyScope.read(context).now.settings.signIns.keys)
      if (other != way) other == SignIn.email ? 'your email' : other.name,
  ].join(' or ');

  void _askToConnect(BuildContext context, SignIn way) {
    if (way == SignIn.email) return openFullPage(context, const AddEmail());
    final google = way == SignIn.google ? ' It doesn’t let Sumbeam read your Gmail.' : '';
    showQuestion(
      context,
      title: 'Connect ${way.name}?',
      text:
          'You can then sign in with ${way.name} or ${_others(context, way)}. Your entries stay in this account.$google',
      firstIsMain: true,
      answers: [('Continue to ${way.name}', () => _connect(way)), ('Not now', () {})],
    );
  }

  void _askToRemove(BuildContext context, SignIn way) {
    final signIns = MoneyScope.read(context).now.settings.signIns;
    if (way == SignIn.email) {
      showQuestion(
        context,
        title: 'Your email always works',
        text: 'A code sent to ${signIns[way]} opens this account, so you can’t lose your way in.',
        firstIsMain: true,
        answers: [('OK', () {})],
      );
      return;
    }
    final others = _others(context, way);
    if (others.isEmpty) {
      showQuestion(
        context,
        title: 'This is your only way in',
        text: 'Connect another one before you remove ${way.name}, so you don’t lose your account.',
        firstIsMain: true,
        answers: [('OK', () {})],
      );
      return;
    }
    showQuestion(
      context,
      title: 'Disconnect ${way.name}?',
      text: 'You can still sign in with $others. Your entries stay as they are.',
      firstIsMain: true,
      answers: [('Disconnect', () => _disconnect(way)), ('Keep it', () {})],
    );
  }

  void _connect(SignIn way) => _ask((server) async {
    // In the web app, Sumbeam opens again after Google's page and says how it went.
    if (await server.connect(way)) _show(way, isConnected: true);
  });

  void _disconnect(SignIn way) => _ask((server) async {
    await server.disconnect(way);
    _show(way, isConnected: false);
  });

  Future<void> _ask(Future<void> Function(Server server) work) async {
    if (_isBusy) return;
    _isBusy = true;
    final store = MoneyScope.read(context);
    try {
      await work(ServerScope.of(context));
    } on ServerProblem catch (problem) {
      store.say(problem.message);
    } finally {
      _isBusy = false;
    }
  }

  /// The server has done it already, so there is nothing to save or undo.
  void _show(SignIn way, {required bool isConnected}) {
    if (!mounted) return;
    final store = MoneyScope.read(context);
    final settings = store.now.settings;
    final signIns = {...settings.signIns}..remove(way);
    if (isConnected) signIns[way] = '';
    store
      ..show(store.now.copyWith(settings: settings.copyWith(signIns: signIns)))
      ..say('${way.name} is ${isConnected ? 'connected' : 'disconnected'}');
  }
}
