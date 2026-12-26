import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../shared/detail_page.dart';
import '../shared/small_parts.dart';

class PhonesPage extends StatelessWidget {
  const PhonesPage({super.key});

  @override
  Widget build(BuildContext context) => DetailPage(
    title: 'Phones signed in',
    children: [
      const ListCard(
        children: [ListRow(icon: AppIcon.phone, name: 'This phone', detail: 'In use now', hasLine: false)],
      ),
      Paragraph(
        'A phone you sign in on later shows up here, and you can remove it if you lose it.',
        color: Look.of(context).quietInk,
      ),
    ],
  );
}
