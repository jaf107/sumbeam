import 'package:material_ui/material_ui.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/looks.dart';
import '../look/words.dart';
import '../money/days.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../setup/setup_page.dart';
import '../shared/big_button.dart';

/// Shows while the iPhone keeps the Keychain shut, right after a restart (`kept_here_phone.dart`). It only waits:
/// it never makes or replaces a key. Sumbeam replaces it by itself once the Keychain can be read.
class UnlockOncePage extends StatelessWidget {
  const UnlockOncePage({super.key, required this.onTryAgain});

  final VoidCallback onTryAgain;

  @override
  Widget build(BuildContext context) => SetupPage(
    icon: AppIcon.lock,
    title: 'Unlock your iPhone once',
    text: 'After a restart, iPhones keep Sumbeam’s key closed until you unlock. Your money is safe.',
    buttons: [BigButton('Try again', onTap: onTryAgain)],
    children: [
      Words('Sumbeam tries again by itself when you unlock.', size: WordSize.small, color: Look.of(context).quietInk),
    ],
  );
}

/// [UnlockOncePage] on its own, before Sumbeam can read the person's settings. So it has the usual look.
class UnlockOnceApp extends StatefulWidget {
  const UnlockOnceApp({super.key, required this.onTryAgain});

  final VoidCallback onTryAgain;

  @override
  State<UnlockOnceApp> createState() => _UnlockOnceAppState();
}

class _UnlockOnceAppState extends State<UnlockOnceApp> {
  // Empty. The page's notice bar needs one.
  late final _store = MoneyStore(MyMoney.forNewPerson(today()));

  static DateTime today() {
    final now = DateTime.now();
    return day(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    builder: (context, page) => MoneyScope(
      store: _store,
      child: LookScope(
        look: lookFor(LookName.sumbeam, dark: MediaQuery.platformBrightnessOf(context) == Brightness.dark),
        child: page!,
      ),
    ),
    home: UnlockOncePage(onTryAgain: widget.onTryAgain),
  );
}
