import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/money_store.dart';
import '../shared/choice_sheet.dart';
import '../shared/detail_page.dart';
import '../shared/not_built_yet.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import 'settings.dart';

/// Connects or removes a way to sign in. The last one can't be removed, or the account would be lost.
class SignInPage extends StatelessWidget {
  const SignInPage({super.key});

  @override
  Widget build(BuildContext context) {
    final signIns = MoneyScope.of(context).now.settings.signIns;
    return DetailPage(
      title: 'How you sign in',
      subtitle: 'Each of these opens this same account.',
      children: [
        ListCard(
          children: [
            for (final way in SignIn.values)
              ListRow(
                icon: way == SignIn.email ? AppIcon.mail : AppIcon.person,
                name: way.name,
                detail: switch (signIns[way]) {
                  null => 'Not connected',
                  '' => 'Connected',
                  final address => address,
                },
                amount: signIns.containsKey(way) ? '' : 'Connect',
                hasLine: way != SignIn.values.first,
                hasArrow: true,
                onTap: () => signIns.containsKey(way) ? _askToRemove(context, way) : _askToConnect(context, way),
              ),
          ],
        ),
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
    if (way == SignIn.email) return openPage(context, const NotBuiltYet('Add your email'));
    final google = way == SignIn.google ? ' It doesn’t let Sumbeam read your Gmail.' : '';
    showQuestion(
      context,
      title: 'Connect ${way.name}?',
      text:
          'You can then sign in with ${way.name} or ${_others(context, way)}. Your entries stay in this account.$google',
      firstIsMain: true,
      answers: [
        ('Continue to ${way.name}', () => _set(context, way, '', '${way.name} is connected')),
        ('Not now', () {}),
      ],
    );
  }

  void _askToRemove(BuildContext context, SignIn way) {
    final others = _others(context, way);
    final isEmail = way == SignIn.email;
    if (others.isEmpty) {
      showQuestion(
        context,
        title: 'This is your only way in',
        text:
            'Connect another one before you remove ${isEmail ? 'your email' : way.name}, so you don’t lose your '
            'account.',
        firstIsMain: true,
        answers: [('OK', () {})],
      );
      return;
    }
    showQuestion(
      context,
      title: isEmail ? 'Remove your email?' : 'Disconnect ${way.name}?',
      text: 'You can still sign in with $others. Your entries stay as they are.',
      firstIsMain: true,
      answers: [
        (
          isEmail ? 'Remove' : 'Disconnect',
          () => _set(context, way, null, isEmail ? 'Email removed' : '${way.name} disconnected'),
        ),
        ('Keep it', () {}),
      ],
    );
  }

  /// A null address removes the way.
  void _set(BuildContext context, SignIn way, String? address, String notice) {
    final store = MoneyScope.read(context);
    final settings = store.now.settings;
    final signIns = {...settings.signIns}..remove(way);
    if (address != null) signIns[way] = address;
    store.change(
      store.now.copyWith(settings: settings.copyWith(signIns: signIns)),
      notice: notice,
    );
  }
}
