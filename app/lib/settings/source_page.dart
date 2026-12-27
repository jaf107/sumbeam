import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/account.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../money/setup_left.dart';
import '../money/source.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../setup/paste_page.dart';
import '../setup/sms_setup.dart';
import '../setup/this_device.dart';
import '../shared/big_button.dart';
import '../shared/choice_sheet.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import '../shared/split_page.dart';
import 'email_start_row.dart';

/// Whether Gmail or SMS works, what it found, and how to turn it off.
class SourcePage extends StatelessWidget implements AboutOne {
  const SourcePage(this.kind, {super.key});

  final SourceKind kind;

  @override
  Object get one => kind;

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final source = money.sourceOf(kind);
    final isGmail = kind == SourceKind.gmail;
    return DetailPage(
      title: switch (source.state) {
        SourceState.working => '${kind.name} is working',
        SourceState.stopped => source.problem,
        SourceState.turnedOff => '${kind.name} isn’t connected',
        SourceState.notSetUp => 'bKash isn’t set up yet',
      },
      subtitle: switch (source.state) {
        SourceState.working when source.latest.isEmpty => 'New ones become entries by themselves.',
        SourceState.working =>
          isGmail ? 'The latest bank email came ${source.latest}.' : 'The latest SMS came ${source.latest}.',
        SourceState.stopped =>
          isGmail
              ? 'No bank emails since ${source.since}. Google asks for permission again now and then. Nothing is lost, '
                    'and the missing days are filled in when you reconnect.'
              : 'You usually have one every few days. Your iPhone may have turned the Shortcut off.',
        SourceState.turnedOff =>
          isGmail ? 'New bank emails don’t become entries.' : 'Entries from SMS don’t appear by themselves.',
        SourceState.notSetUp =>
          'It only sends SMS, so your iPhone passes them on through a Shortcut. It takes about 2 minutes, once.',
      },
      children: [
        if (!source.isWorking)
          BigButton(switch ((isGmail, source.state == SourceState.stopped)) {
            (true, true) => 'Reconnect',
            (true, false) => 'Connect Gmail',
            (false, true) => 'Set it up again',
            (false, false) => 'Set it up',
          }, onTap: () => isGmail ? _connectGmail(context) : _setUpSms(context)),
        if (!isGmail)
          ListCard(
            children: [
              ListRow(
                icon: AppIcon.note,
                name: 'Paste an SMS',
                detail: 'For one that didn’t arrive by itself',
                hasLine: false,
                hasArrow: true,
                onTap: () => _pasteSms(context),
              ),
              if (money.setupLeft.contains(SetupTask.sms))
                ListRow(
                  icon: AppIcon.skip,
                  name: 'I don’t need this',
                  detail: 'You can still set it up later in Settings',
                  hasArrow: true,
                  onTap: () => _set(context, SourceState.turnedOff, 'Left out of your setup'),
                ),
            ],
          ),
        if (!isGmail && source.state == SourceState.stopped) const _ShortcutChecks(),
        if (isGmail && source.isWorking) const ListCard(children: [CardHeading('How far back'), EmailStartRow()]),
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
        if (source.state == SourceState.working || source.state == SourceState.stopped)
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
    store.change(store.now.withSource(kind, state));
    // Without Undo, because Google or the phone has changed too.
    store.say(notice);
  }

  Future<void> _connectGmail(BuildContext context) async {
    final store = MoneyScope.read(context);
    try {
      final answer = await ServerScope.of(context).connectGmail();
      if (!context.mounted) return;
      if (answer == GmailAnswer.allowed) return _set(context, SourceState.working, 'Gmail is connected');
      store.say('Gmail isn’t connected. Google didn’t get your permission.');
    } on ServerProblem catch (problem) {
      store.say(problem.message);
    }
  }

  void _setUpSms(BuildContext context) => openFullPage(
    context,
    Builder(
      builder: (page) => SmsSetup(
        canPassSms: thisDevice.isIphone,
        onBack: () => Navigator.pop(page),
        onLater: () => Navigator.pop(page),
        onDone: (account) => _smsWorks(page, account, '${account.name} is connected'),
      ),
    ),
  );

  void _pasteSms(BuildContext context) => openFullPage(
    context,
    Builder(
      builder: (page) => PastePage(
        title: 'Paste an SMS',
        onBack: () => Navigator.pop(page),
        onRead: (account) => _smsWorks(page, account, 'Read. It’s in ${account.name}'),
      ),
    ),
  );

  void _smsWorks(BuildContext page, Account account, String notice) {
    final store = MoneyScope.read(page);
    Navigator.pop(page);
    store.change(store.now.withSmsFrom(account));
    store.say(notice);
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
