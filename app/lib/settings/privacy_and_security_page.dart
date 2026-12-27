import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import 'download_entries.dart';
import 'privacy_page.dart';

/// What protects the money data, and what the person can take with them.
class PrivacyAndSecurityPage extends StatelessWidget {
  const PrivacyAndSecurityPage({super.key});

  @override
  Widget build(BuildContext context) => DetailPage(
    title: 'Privacy and security',
    children: [
      const ListCard(
        children: [
          ListRow(icon: AppIcon.lock, name: 'Passcode', detail: 'Asked when you open Sumbeam', hasLine: false),
        ],
      ),
      ListCard(
        children: [
          const CardHeading('Your data'),
          ListRow(
            icon: AppIcon.eye,
            name: 'What Sumbeam keeps',
            detail: 'And what it never sees',
            hasArrow: true,
            onTap: () => openPage(context, const PrivacyPage()),
          ),
          ListRow(
            icon: AppIcon.download,
            name: 'Download my entries',
            detail: 'A spreadsheet file',
            hasArrow: true,
            onTap: () => downloadEntries(context),
          ),
        ],
      ),
    ],
  );
}
