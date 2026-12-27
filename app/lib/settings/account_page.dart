import 'dart:async';

import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/words.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../shared/detail_page.dart';
import '../shared/link_button.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import 'delete_page.dart';
import 'phones_card.dart';
import 'settings.dart';
import 'sign_in_card.dart';
import 'sign_out.dart';
import 'signed_in_phone.dart';

/// How the person signs in, where the account is open, and the ways out.
class AccountSettingsPage extends StatefulWidget {
  const AccountSettingsPage({super.key});

  @override
  State<AccountSettingsPage> createState() => _AccountSettingsPageState();
}

class _AccountSettingsPageState extends State<AccountSettingsPage> {
  Set<SignIn> _ways = const {SignIn.email};

  /// Null until the server has answered. The page waits for it, so that no card moves another one down.
  List<SignedInPhone>? _phones;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final server = ServerScope.of(context);
    setState(() => _problem = null);
    try {
      final (ways, phones) = await (server.waysIn(), server.phones()).wait;
      if (!mounted) return;
      setState(() {
        _ways = ways;
        _phones = phones;
      });
    } on ParallelWaitError<(Set<SignIn>?, List<SignedInPhone>?), (AsyncError?, AsyncError?)> catch (error) {
      final (ways, phones) = error.errors;
      final reason = (phones ?? ways)?.error;
      if (!mounted) return;
      setState(() => _problem = reason is ServerProblem ? reason.message : ServerProblem.noInternet.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final phones = _phones;
    final problem = _problem;
    return DetailPage(
      title: 'Account',
      children: [
        if (phones == null && problem == null)
          const Paragraph('Looking…')
        else ...[
          SignInCard(_ways),
          if (phones != null) PhonesCard(phones, onChanged: _load),
          ListCard(
            children: [
              ListRow(
                icon: AppIcon.back,
                name: 'Sign out',
                hasLine: false,
                hasArrow: true,
                onTap: () => askToSignOut(context),
              ),
              ListRow(
                icon: AppIcon.trash,
                name: 'Delete my account',
                hasArrow: true,
                onTap: () => openPage(context, const DeletePage()),
              ),
            ],
          ),
          if (problem != null) ...[Paragraph(problem), LinkButton('Try again', onTap: _load)],
        ],
      ],
    );
  }
}
