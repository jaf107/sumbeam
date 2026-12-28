import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../money/money_store.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../shared/choice_sheet.dart';
import '../shared/small_parts.dart';
import 'signed_in_phone.dart';

/// Where the account is open. A lost phone can be signed out from here.
class PhonesCard extends StatelessWidget {
  const PhonesCard(this.phones, {super.key, required this.onChanged});

  final List<SignedInPhone> phones;

  /// Called once a phone is signed out.
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final today = MoneyScope.of(context).now.today;
    return ListCard(
      children: [
        const CardHeading('Signed in on'),
        for (final phone in phones)
          ListRow(
            icon: AppIcon.phone,
            name: phone.name,
            detail: phone.whenUsed(today),
            hasArrow: !phone.isThis,
            onTap: phone.isThis ? null : () => _ask(context, phone),
          ),
      ],
    );
  }

  void _ask(BuildContext context, SignedInPhone phone) => showQuestion(
    context,
    title: 'Sign out ${phone.name}?',
    text: 'Your entries leave it within an hour of it being online, and it needs a new sign-in to open Sumbeam again.',
    firstIsMain: true,
    answers: [('Sign it out', () => _signOut(context, phone)), ('Keep it', () {})],
  );

  Future<void> _signOut(BuildContext context, SignedInPhone phone) async {
    final store = MoneyScope.read(context);
    try {
      await ServerScope.of(context).signOutPhone(phone.id);
      store.say('${phone.name} is signed out');
      onChanged();
    } on ServerProblem catch (problem) {
      store.say(problem.message);
    }
  }
}
