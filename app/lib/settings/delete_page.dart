import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/service_logo.dart';
import '../shared/account_icon.dart';
import '../shared/big_button.dart';
import '../shared/detail_page.dart';
import '../shared/small_parts.dart';
import 'download_entries.dart';
import 'sign_out.dart';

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
      BigButton('Delete everything', isDestructive: true, onTap: () => askToDelete(context)),
    ],
  );
}
