import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/money_store.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../shared/choice_sheet.dart';
import '../shared/detail_page.dart';
import '../shared/link_button.dart';
import '../shared/room.dart';
import '../shared/small_parts.dart';
import 'signed_in_phone.dart';

/// Where the account is open. A lost phone can be signed out from here.
class PhonesPage extends StatefulWidget {
  const PhonesPage({super.key});

  @override
  State<PhonesPage> createState() => _PhonesPageState();
}

class _PhonesPageState extends State<PhonesPage> {
  /// Null until the server has answered.
  List<SignedInPhone>? _phones;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _problem = null);
    try {
      final phones = await ServerScope.of(context).phones();
      if (mounted) setState(() => _phones = phones);
    } on ServerProblem catch (problem) {
      if (mounted) setState(() => _problem = problem.message);
    }
  }

  void _ask(SignedInPhone phone) => showQuestion(
    context,
    title: 'Sign out ${phone.name}?',
    text: 'It can’t open Sumbeam after that without a new code from your email.',
    firstIsMain: true,
    answers: [('Sign it out', () => _signOut(phone)), ('Keep it', () {})],
  );

  Future<void> _signOut(SignedInPhone phone) async {
    final store = MoneyScope.read(context);
    try {
      await ServerScope.of(context).signOutPhone(phone.id);
      store.say('${phone.name} is signed out');
      if (mounted) await _load();
    } on ServerProblem catch (problem) {
      store.say(problem.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = MoneyScope.of(context).now.today;
    return DetailPage(
      title: RoomScope.deviceName(context) == 'phone' ? 'Phones signed in' : 'Signed in on',
      children: [
        // Above the list, which is only there once the server has answered.
        Paragraph(
          'Lost a phone? Tap it to sign it out. Your entries leave it within an hour of it being online. Without '
          'internet they stay on it, so keep a screen lock on the phone too.',
          color: Look.of(context).quietInk,
        ),
        if (_phones case final phones?)
          ListCard(
            children: [
              for (final (i, phone) in phones.indexed)
                ListRow(
                  icon: AppIcon.phone,
                  name: phone.name,
                  detail: phone.whenUsed(today),
                  hasLine: i > 0,
                  hasArrow: !phone.isThis,
                  onTap: phone.isThis ? null : () => _ask(phone),
                ),
            ],
          )
        else if (_problem == null)
          const Paragraph('Looking…'),
        if (_problem case final problem?) ...[Paragraph(problem), LinkButton('Try again', onTap: _load)],
      ],
    );
  }
}
