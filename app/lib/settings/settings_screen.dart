import 'package:flutter/widgets.dart';

import '../inbox/inbox_screen.dart';
import '../look/icons.dart';
import '../money/money_store.dart';
import '../server/server_scope.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/room.dart';
import '../shared/small_parts.dart';
import '../shared/split_page.dart';
import 'account_page.dart';
import 'add_account_page.dart';
import 'appearance_page.dart';
import 'email_and_sms_page.dart';
import 'notices_page.dart';
import 'privacy_and_security_page.dart';
import 'settings.dart';
import 'sign_out.dart';
import 'your_money_page.dart';

/// The groups of settings. A new setting goes on the page of its group, not here.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final settings = money.settings;
    final waiting = money.waitingInInbox;
    // A guest has no account: the row offers one, and leaving means deleting.
    final isGuest = ServerScope.of(context).isGuest;
    return DetailPage(
      title: 'Settings',
      children: [
        ListCard(
          children: [
            if (isGuest)
              ListRow(
                icon: AppIcon.person,
                name: 'Add an account to sync',
                detail: 'If this ${RoomScope.deviceName(context)} is lost, so are your entries',
                hasLine: false,
                hasArrow: true,
                onTap: () => openAddAccount(context),
              )
            else
              _row(
                context,
                AppIcon.person,
                'Account',
                settings.signIns[SignIn.email] ?? 'Sign-in and phones',
                const AccountSettingsPage(),
                hasLine: false,
              ),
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
            _row(
              context,
              AppIcon.mail,
              'Email and SMS',
              EmailAndSmsPage.inShort(money),
              const EmailAndSmsPage(),
              needsAnswer: EmailAndSmsPage.needsPerson(money),
              hasLine: false,
            ),
            _row(context, AppIcon.wallet, 'Your money', 'Salary, bills, categories', const YourMoneyPage()),
            _row(context, AppIcon.bell, 'Reminders', _notices(remindersOn(settings)), const NoticesPage()),
            _row(context, AppIcon.paint, 'Appearance', 'Theme and icons', const AppearancePage()),
            _row(context, AppIcon.lock, 'Privacy and security', 'Your data', const PrivacyAndSecurityPage()),
          ],
        ),
        ListCard(
          children: [
            ListRow(
              icon: isGuest ? AppIcon.trash : AppIcon.back,
              name: isGuest ? 'Delete everything' : 'Sign out',
              hasLine: false,
              isDestructive: true,
              onTap: () => isGuest ? askToDeleteEverything(context) : askToSignOut(context),
            ),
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
    isOpen: Beside.isOpen(context, page),
    onTap: () => openPage(context, page),
  );

  String _notices(int on) => switch (on) {
    0 => 'Off',
    _ when on == reminderSwitches.length => 'All on',
    _ => '$on of ${reminderSwitches.length} on',
  };
}
