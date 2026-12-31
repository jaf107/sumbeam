import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/service_logo.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../money/source.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../shared/account_icon.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import 'check_now_row.dart';
import 'email_start_row.dart';
import 'read_again_page.dart';
import 'sms_arrived.dart';
import 'source_page.dart';

/// Where entries come from by themselves, and what the person can do about it.
class EmailAndSmsPage extends StatelessWidget {
  const EmailAndSmsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final gmail = money.sourceOf(SourceKind.gmail);
    return DetailPage(
      title: 'Email and SMS',
      children: [
        // The Android app can't connect Gmail yet, but it shows a Gmail connected elsewhere.
        if (ServerScope.of(context).mayConnectGmail || gmail.state != SourceState.turnedOff)
          ListCard(
            children: [
              _source(context, gmail),
              if (gmail.isWorking) ...[
                const CheckNowRow(),
                const EmailStartRow(),
                ListRow(
                  icon: AppIcon.search,
                  name: 'Read a period again',
                  detail: 'For emails Sumbeam missed',
                  hasArrow: true,
                  onTap: () => _readAgain(context),
                ),
              ],
            ],
          ),
        ListCard(
          children: [
            _source(context, money.sourceOf(SourceKind.sms)),
            ListRow(icon: AppIcon.note, name: 'Paste an SMS', hasArrow: true, onTap: () => pasteSms(context)),
          ],
        ),
      ],
    );
  }

  Future<void> _readAgain(BuildContext context) async {
    final store = MoneyScope.read(context);
    try {
      final start = await ServerScope.of(context).emailStart();
      if (!context.mounted) return;
      if (start == null) return store.say(ServerProblem.noInternet.message);
      openPage(context, ReadAgainPage(start));
    } on ServerProblem catch (problem) {
      store.say(problem.message);
    }
  }

  Widget _source(BuildContext context, Source source) => ListRow(
    icon: source.kind == SourceKind.gmail ? AppIcon.mail : AppIcon.message,
    picture: source.kind == SourceKind.gmail ? const ServiceTile(ServiceLogo.gmail) : null,
    name: source.kind.name,
    detail: switch (source.state) {
      SourceState.working => source.latest.isEmpty ? 'Working' : 'Working, last one ${source.latest}',
      SourceState.stopped => 'Nothing since ${source.since}',
      SourceState.turnedOff => 'Not connected',
      SourceState.notSetUp => 'Not set up yet',
    },
    needsAnswer: _waits(source),
    hasLine: false,
    hasArrow: true,
    onTap: () => openPage(context, SourcePage(source.kind)),
  );

  static bool _waits(Source source) => source.state.needsPerson || source.state == SourceState.notSetUp;

  /// Whether the row in Settings gets the dot.
  static bool needsPerson(MyMoney money) => SourceKind.values.map(money.sourceOf).any(_waits);

  /// How both are doing, for the row in Settings.
  static String inShort(MyMoney money) {
    final sources = SourceKind.values.map(money.sourceOf);
    final waiting = sources.where(_waits);
    if (waiting.length > 1) return 'Both need you';
    if (waiting.firstOrNull case final source?) return '${source.kind.name} needs you';
    final working = sources.where((source) => source.isWorking);
    return switch (working.length) {
      0 => 'Not connected',
      1 => '${working.first.kind.name} is working',
      _ => 'Both working',
    };
  }
}
