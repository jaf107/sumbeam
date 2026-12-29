import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../money/money_store.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../setup/sign_in_pages.dart';
import '../look/service_logo.dart';
import '../shared/account_icon.dart';
import '../shared/big_button.dart';
import '../shared/detail_page.dart';
import '../shared/small_parts.dart';
import '../shared/open_page.dart';
import 'download_entries.dart';

/// Says what goes before anything does.
class DeletePage extends StatelessWidget {
  const DeletePage({super.key});

  @override
  Widget build(BuildContext context) => DetailPage(
    title: 'Delete your account?',
    subtitle: 'This can’t be undone.',
    children: [
      const ListCard(
        children: [
          ListRow(
            icon: AppIcon.list,
            name: 'All your entries and balances',
            detail: 'Removed from our servers',
            hasLine: false,
          ),
          ListRow(picture: ServiceTile(ServiceLogo.gmail), name: 'Gmail access', detail: 'Ended straight away'),
          ListRow(icon: AppIcon.bank, name: 'Your bank accounts', detail: 'Not touched. Sumbeam only reads alerts.'),
        ],
      ),
      BigButton('Download my entries first', isMain: false, onTap: () => downloadEntries(context)),
      BigButton('Delete everything', isDestructive: true, onTap: () => _askForCode(context)),
    ],
  );
}

/// Deleting needs a code from the account's email, so someone with only a stolen sign-in can't. The code page is the
/// last question: typing the code is the yes.
Future<void> _askForCode(BuildContext context) async {
  final (server, store) = (ServerScope.of(context), MoneyScope.read(context));
  try {
    final email = await server.sendDeleteCode();
    if (!context.mounted) return;
    openFullPage(
      context,
      Builder(
        builder: (page) => TypeCodePage(
          email: email,
          onBack: () => Navigator.of(page).pop(),
          deletes: (code) async {
            await server.deleteAccount(email, code);
            if (page.mounted) ServerScope.leave(page);
          },
        ),
      ),
    );
  } on ServerProblem catch (problem) {
    store.say(problem.message);
  }
}
