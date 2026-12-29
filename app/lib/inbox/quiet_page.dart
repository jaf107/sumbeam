import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../money/days.dart';
import '../money/money_store.dart';
import '../money/quiet.dart';
import '../money/source.dart';
import '../settings/source_page.dart';
import '../shared/big_button.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import '../shared/split_page.dart';

/// A bank that went quiet: when it last wrote, and how. Its setup may be broken, or the person didn't use it.
class QuietPage extends StatelessWidget implements AboutOne {
  const QuietPage(this.id, {super.key});

  /// `Quiet.id`.
  final String id;

  @override
  Object get one => id;

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final quiet = money.quietSources(money.today).where((q) => q.id == id).firstOrNull;
    if (quiet == null) return const DetailPage(title: 'Nothing to check');
    return DetailPage(
      title: quiet.title,
      titleMayWrap: true,
      subtitle: '${quiet.usually} Payments may be missing.',
      children: [
        ListCard(
          children: [
            ListRow(icon: AppIcon.calendar, name: 'Last message', amount: quiet.last.shortName),
            ListRow(
              icon: quiet.kind == SourceKind.sms ? AppIcon.message : AppIcon.mail,
              name: 'Where it comes from',
              amount: quiet.way,
            ),
          ],
        ),
        BigButton('Check my ${quiet.way.toLowerCase()} setup', onTap: () => openPage(context, SourcePage(quiet.kind))),
        BigButton('I didn’t use it', isMain: false, onTap: () => answerQuiet(context, quiet, forGood: false)),
        BigButton(
          'Stop asking for ${quiet.account.name}',
          isMain: false,
          onTap: () => answerQuiet(context, quiet, forGood: true),
        ),
      ],
    );
  }
}

/// The card in the Inbox gives the same answers.
void answerQuiet(BuildContext context, Quiet quiet, {required bool forGood}) {
  final store = MoneyScope.read(context);
  store.change(
    store.now.withQuietAnswered(quiet, forGood: forGood),
    notice: forGood ? 'Sumbeam won’t ask about ${quiet.account.name} again' : 'Sumbeam asks again if it goes quiet',
  );
}
