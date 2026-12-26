import 'package:flutter/widgets.dart';

import '../inbox/inbox_screen.dart';
import '../look/icons.dart';
import '../look/looks.dart';
import '../money/days.dart';
import '../money/investment.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../money/source.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import '../shared/switch_row.dart';
import 'categories_page.dart';
import 'entries_file.dart';
import 'notices_page.dart';
import 'phones_page.dart';
import 'privacy_page.dart';
import 'save_file.dart';
import 'settings.dart';
import 'sign_in_page.dart';
import 'source_page.dart';
import 'theme_page.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = MoneyScope.of(context);
    final money = store.now;
    final settings = money.settings;
    final waiting = money.waitingInInbox;
    void save(Settings changed) => store.change(money.copyWith(settings: changed));
    return DetailPage(
      title: 'Settings',
      children: [
        ListCard(
          children: [
            _row(
              context,
              AppIcon.person,
              'How you sign in',
              _ways(settings.signIns.keys),
              const SignInPage(),
              hasLine: false,
            ),
            _row(
              context,
              AppIcon.inbox,
              'Inbox',
              waiting == 0 ? 'Nothing is waiting' : '$waiting waiting for your answer',
              const InboxScreen(),
              needsAnswer: waiting > 0,
            ),
          ],
        ),
        if (money.sources.isNotEmpty)
          ListCard(
            children: [
              const CardHeading('Where entries come from'),
              for (final source in money.sources)
                _row(
                  context,
                  source.kind == SourceKind.gmail ? AppIcon.mail : AppIcon.message,
                  source.kind.name,
                  switch (source.state) {
                    SourceState.working => 'Working, last one ${source.latest}',
                    SourceState.stopped => 'Nothing since ${source.since}',
                    SourceState.turnedOff => 'Turned off',
                  },
                  SourcePage(source.kind),
                  needsAnswer: source.state == SourceState.stopped,
                ),
            ],
          ),
        ListCard(
          children: [
            const CardHeading('Your money'),
            SwitchRow(
              icon: AppIcon.cash,
              name: 'Ask about cash once a week',
              detail: _nextCount(money),
              isOn: settings.asksAboutCash,
              onChange: (isOn) => save(settings.copyWith(asksAboutCash: isOn)),
            ),
            if (money.investments.any((one) => one.kind != InvestmentKind.hasEnd))
              SwitchRow(
                icon: AppIcon.chart,
                name: 'Ask what investments are worth',
                detail: settings.asksWorth ? 'Once a month' : 'Off. You can still update them in Accounts',
                isOn: settings.asksWorth,
                onChange: (isOn) => save(settings.copyWith(asksWorth: isOn)),
              ),
            _row(context, AppIcon.tag, 'Categories', '${money.categories.length} categories', const CategoriesPage()),
          ],
        ),
        ListCard(
          children: [
            const CardHeading('This phone'),
            _row(context, AppIcon.paint, 'Theme', _theme(settings), const ThemePage()),
            _row(
              context,
              AppIcon.bell,
              'Notifications',
              '${settings.notices.length} of ${NoticeAbout.values.length} on',
              const NoticesPage(),
            ),
          ],
        ),
        ListCard(
          children: [
            const CardHeading('Your data'),
            _row(context, AppIcon.eye, 'What Sumbeam keeps', 'And what it never sees', const PrivacyPage()),
            ListRow(
              icon: AppIcon.download,
              name: 'Download my entries',
              detail: 'A spreadsheet file',
              hasArrow: true,
              onTap: () {
                final isSaved = saveFile('sumbeam-entries.csv', entriesFile(money.entries));
                store.say(isSaved ? 'Your entries are downloaded' : 'This works in the web app for now');
              },
            ),
            _row(context, AppIcon.phone, 'Phones signed in', 'This phone only', const PhonesPage()),
          ],
        ),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    AppIcon icon,
    String name,
    String detail,
    Widget page, {
    bool needsAnswer = false,
    bool hasLine = true,
  }) => ListRow(
    icon: icon,
    name: name,
    detail: detail,
    needsAnswer: needsAnswer,
    hasLine: hasLine,
    hasArrow: true,
    onTap: () => openPage(context, page),
  );

  String _ways(Iterable<SignIn> ways) =>
      ways.isEmpty ? 'Nothing connected yet' : ways.map((way) => way.name).join(', ');

  String _nextCount(MyMoney money) {
    if (!money.settings.asksAboutCash) return 'Off. You can still count it in Accounts';
    final counted = money.accounts.map((a) => a.countedOn).nonNulls.firstOrNull;
    if (counted == null) return 'A week after you first count it';
    final next = counted.add(const Duration(days: 7));
    return next.isAfter(money.today) ? 'Next on ${next.longName}' : 'Waiting in your Inbox';
  }

  String _theme(Settings settings) {
    final own = settings.ownColours.containsKey(settings.look) ? ', your colours' : '';
    return '${themeName(settings.look)}$own, ${settings.lightOrDark.inSentence}';
  }
}
