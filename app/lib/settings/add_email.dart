import 'package:flutter/widgets.dart';

import '../money/money_store.dart';
import '../setup/sign_in_pages.dart';
import 'settings.dart';

/// Adds an email as one more way into the same account. Uses the same two pages as signing up.
class AddEmail extends StatefulWidget {
  const AddEmail({super.key});

  @override
  State<AddEmail> createState() => _AddEmailState();
}

class _AddEmailState extends State<AddEmail> {
  /// Where the code went. Null until then.
  String? _email;

  Future<void> _done(String email) async {
    final store = MoneyScope.read(context);
    final settings = store.now.settings;
    Navigator.pop(context);
    store.change(
      store.now.copyWith(settings: settings.copyWith(signIns: {...settings.signIns, SignIn.email: email})),
      notice: 'Email is connected',
    );
  }

  @override
  Widget build(BuildContext context) => switch (_email) {
    null => TypeEmailPage(
      forThisAccount: true,
      onBack: () => Navigator.pop(context),
      onSent: (email) => setState(() => _email = email),
    ),
    final email => TypeCodePage(
      email: email,
      forThisAccount: true,
      onBack: () => setState(() => _email = null),
      onSignedIn: (_) => _done(email),
    ),
  };
}
