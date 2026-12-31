import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../server/server_scope.dart';
import '../shared/detail_page.dart';
import '../shared/room.dart';
import '../shared/small_parts.dart';

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) => DetailPage(
    title: 'What Sumbeam keeps',
    children: [
      ListCard(
        children: [
          const CardHeading('It keeps'),
          const ListRow(icon: AppIcon.list, name: 'Your entries and balances', detail: 'Until you delete them'),
          const ListRow(
            icon: AppIcon.message,
            name: 'The text of bank messages',
            detail: '90 days, then it’s deleted. The entry and the words it was read from stay.',
          ),
          // A guest keeps it all on the device (P3).
          if (ServerScope.of(context).isGuest) ...[
            ListRow(
              icon: AppIcon.phone,
              name: 'All of it on this ${RoomScope.deviceName(context)}',
              detail: 'Encrypted. Nothing about you or your money goes to our server.',
            ),
            const ListRow(
              icon: AppIcon.person,
              name: 'An account with no name or email',
              detail: 'Only once you connect Gmail, so our server can renew Google’s key',
            ),
          ] else ...const [
            ListRow(
              icon: AppIcon.cloud,
              name: 'All of it on our server',
              detail: 'Encrypted, and locked to your account',
            ),
            ListRow(
              icon: AppIcon.phone,
              name: 'A copy on this phone',
              detail: 'Encrypted, for when there’s no internet. Signing out removes it.',
            ),
          ],
        ],
      ),
      const ListCard(
        children: [
          CardHeading('It never saves'),
          ListRow(icon: AppIcon.skip, name: 'Login codes', detail: 'Skipped as soon as they’re spotted'),
          ListRow(
            icon: AppIcon.mail,
            name: 'Personal messages',
            detail: 'Checked for money, then forgotten straight away',
          ),
        ],
      ),
      const ListCard(
        children: [
          CardHeading('It never asks for'),
          ListRow(
            icon: AppIcon.lock,
            name: 'Bank passwords, PINs or card numbers',
            detail: 'If someone asks, it isn’t Sumbeam',
          ),
        ],
      ),
      const ListCard(
        children: [
          CardHeading('It can’t'),
          ListRow(icon: AppIcon.swap, name: 'Move your money', detail: 'It only reads alerts'),
        ],
      ),
    ],
  );
}
