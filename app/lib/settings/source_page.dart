import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../money/source.dart';
import '../shared/big_button.dart';
import '../shared/choice_sheet.dart';
import '../shared/detail_page.dart';
import '../shared/small_parts.dart';

/// Whether Gmail or SMS works, what it found, and how to turn it off.
class SourcePage extends StatelessWidget {
  const SourcePage(this.kind, {super.key});

  final SourceKind kind;

  @override
  Widget build(BuildContext context) {
    final source = MoneyScope.of(context).now.sources.firstWhere((s) => s.kind == kind);
    final isGmail = kind == SourceKind.gmail;
    return DetailPage(
      title: switch (source.state) {
        SourceState.working => '${kind.name} is working',
        SourceState.stopped => source.problem,
        SourceState.turnedOff => '${kind.name} is turned off',
      },
      subtitle: switch (source.state) {
        SourceState.working =>
          isGmail ? 'The latest bank email came ${source.latest}.' : 'The latest SMS came ${source.latest}.',
        SourceState.stopped =>
          isGmail
              ? 'No bank emails since ${source.since}. Google asks for permission again now and then. Nothing is lost, '
                    'and the missing days are filled in when you reconnect.'
              : 'You usually have one every few days. Your iPhone may have turned the Shortcut off.',
        SourceState.turnedOff =>
          isGmail ? 'New bank emails don’t become entries.' : 'Entries from SMS don’t appear by themselves.',
      },
      children: [
        if (!source.isWorking)
          BigButton(
            isGmail ? 'Reconnect' : 'It’s on again',
            onTap: () => _set(context, SourceState.working, '${kind.name} is connected again'),
          ),
        if (!isGmail && source.state == SourceState.stopped) const _ShortcutChecks(),
        if (source.found.isNotEmpty)
          ListCard(
            children: [
              const CardHeading('What it found'),
              for (final (bank, count) in source.found)
                ListRow(
                  icon: isGmail ? AppIcon.bank : AppIcon.message,
                  name: bank,
                  detail: '$count ${isGmail ? 'emails' : 'messages'} in the last 90 days',
                ),
            ],
          ),
        if (source.state != SourceState.turnedOff)
          ListCard(
            children: [
              ListRow(
                icon: AppIcon.skip,
                name: isGmail ? 'Disconnect Gmail' : 'Stop reading SMS',
                detail: 'Entries you already have stay',
                hasLine: false,
                hasArrow: true,
                onTap: () => _askToStop(context),
              ),
            ],
          ),
      ],
    );
  }

  void _set(BuildContext context, SourceState state, String notice) {
    final store = MoneyScope.read(context);
    store.change(store.now.withSource(kind, state), notice: notice);
  }

  void _askToStop(BuildContext context) {
    final isGmail = kind == SourceKind.gmail;
    showQuestion(
      context,
      title: isGmail ? 'Disconnect Gmail?' : 'Stop reading SMS?',
      text: isGmail
          ? 'New bank emails won’t become entries. You can connect it again any time.'
          : 'bKash entries won’t appear by themselves any more.',
      firstIsMain: true,
      answers: [
        (
          isGmail ? 'Disconnect' : 'Stop',
          () => _set(context, SourceState.turnedOff, isGmail ? 'Gmail disconnected' : 'SMS turned off'),
        ),
        ('Keep it', () {}),
      ],
    );
  }
}

class _ShortcutChecks extends StatelessWidget {
  const _ShortcutChecks();

  @override
  Widget build(BuildContext context) => ListCard(
    children: [
      const CardHeading('Check these three'),
      const ListRow(icon: AppIcon.check, name: 'The automation is on', detail: 'Shortcuts, then Automation'),
      const ListRow(icon: AppIcon.check, name: 'It runs immediately', detail: 'Not after asking'),
      const ListRow(icon: AppIcon.check, name: 'Message Contains says Tk', detail: 'With nothing after it'),
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Paragraph('It counts as working again once the next SMS arrives.', color: Look.of(context).quietInk),
      ),
    ],
  );
}
