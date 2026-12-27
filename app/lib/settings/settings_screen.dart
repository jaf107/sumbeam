import 'package:flutter/widgets.dart';

import '../coming_up/coming_up_page.dart';
import '../coming_up/salary_day_page.dart';
import '../inbox/inbox_screen.dart';
import '../look/icons.dart';
import '../look/looks.dart';
import '../look/service_logo.dart';
import '../money/coming_up.dart';
import '../money/days.dart';
import '../money/investment.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../money/source.dart';
import '../shared/account_icon.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/room.dart';
import '../shared/small_parts.dart';
import '../shared/split_page.dart';
import '../shared/switch_row.dart';
import 'account_icons_page.dart';
import 'categories_page.dart';
import 'delete_page.dart';
import 'download_entries.dart';
import 'halal_page.dart';
import 'notices_page.dart';
import 'phones_page.dart';
import 'privacy_page.dart';
import 'settings.dart';
import 'sign_in_page.dart';
import 'sign_out.dart';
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
    final device = RoomScope.deviceName(context);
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
            const ListRow(icon: AppIcon.cloud, name: 'Cloud sync', detail: 'On. The web app always uses it'),
            // On a wide screen the menu has it.
            if (!Room.of(context).isWide)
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
        ListCard(
          children: [
            const CardHeading('Where entries come from'),
            for (final kind in SourceKind.values) _source(context, money.sourceOf(kind)),
          ],
        ),
        ListCard(
          children: [
            const CardHeading('Your money'),
            _row(context, AppIcon.scale, 'Halal or Regular', switch (settings.interestIs) {
              InterestIs.givenAway => 'Halal, interest is kept apart',
              InterestIs.income => 'Regular, interest counts as income',
              null => 'Not chosen yet. Interest counts as income for now',
            }, const HalalPage()),
            _row(
              context,
              AppIcon.calendar,
              'Salary day',
              money.salary?.date == null ? 'Not fixed' : 'Day ${money.salary!.date} of the month',
              const SalaryDayPage(),
            ),
            _row(
              context,
              AppIcon.bill,
              'Monthly bills',
              money.bills.length == 1 ? '1 bill' : '${money.bills.length} bills',
              const ComingUpPage(),
            ),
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
            CardHeading('This $device'),
            const ListRow(
              icon: AppIcon.lock,
              name: 'Passcode',
              detail: 'Asked when you open Sumbeam. Face ID comes with the iPhone app',
            ),
            _row(context, AppIcon.paint, 'Theme', _theme(settings, device), const ThemePage()),
            _row(context, AppIcon.bank, 'Account icons', settings.logoColours.inWords, const AccountIconsPage()),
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
              onTap: () => downloadEntries(context),
            ),
            _row(
              context,
              AppIcon.phone,
              device == 'phone' ? 'Phones signed in' : 'Signed in on',
              'Sign out a lost phone',
              const PhonesPage(),
            ),
            ListRow(
              icon: AppIcon.back,
              name: 'Sign out',
              detail: 'Your entries stay in your account',
              hasArrow: true,
              onTap: () => askToSignOut(context),
            ),
            _row(context, AppIcon.trash, 'Delete my account', 'Removes everything for good', const DeletePage()),
          ],
        ),
      ],
    );
  }

  Widget _source(BuildContext context, Source source) => _row(
    context,
    source.kind == SourceKind.gmail ? AppIcon.mail : AppIcon.message,
    source.kind.name,
    switch (source.state) {
      SourceState.working => source.latest.isEmpty ? 'Working' : 'Working, last one ${source.latest}',
      SourceState.stopped => 'Nothing since ${source.since}',
      SourceState.turnedOff => 'Not connected',
      SourceState.notSetUp => 'Not set up yet',
    },
    SourcePage(source.kind),
    needsAnswer: source.state.needsPerson || source.state == SourceState.notSetUp,
    logo: source.kind == SourceKind.gmail ? ServiceLogo.gmail : null,
  );

  Widget _row(
    BuildContext context,
    AppIcon icon,
    String name,
    String detail,
    Widget page, {
    bool needsAnswer = false,
    bool hasLine = true,
    ServiceLogo? logo,
  }) => ListRow(
    icon: icon,
    picture: logo == null ? null : ServiceTile(logo),
    name: name,
    detail: detail,
    needsAnswer: needsAnswer,
    hasLine: hasLine,
    hasArrow: true,
    isOpen: Beside.isOpen(context, page),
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

  String _theme(Settings settings, String device) {
    final own = settings.ownColours.containsKey(settings.look) ? ', your colours' : '';
    return '${themeName(settings.look)}$own, ${settings.lightOrDark.inSentence.replaceFirst('phone', device)}';
  }
}
