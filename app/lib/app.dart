import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'money/my_money.dart';
import 'activity/activity_days.dart';
import 'activity/activity_screen.dart';
import 'home/home_screen.dart';
import 'look/look.dart';
import 'look/looks.dart';
import 'shared/bottom_bar.dart';
import 'shared/not_built_yet.dart';

/// The whole app: picks light or dark, then shows the tabs.
class SumbeamApp extends StatelessWidget {
  const SumbeamApp({super.key, required this.data, this.look = LookName.sumbeam, this.dark});

  final MyMoney data;
  final LookName look;

  /// Follows the phone's own setting when left out.
  final bool? dark;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Sumbeam',
    debugShowCheckedModeBanner: false,
    // The builder sits above every screen, so all of them get the same look.
    builder: (context, screen) {
      final dark = this.dark ?? MediaQuery.platformBrightnessOf(context) == Brightness.dark;
      return LookScope(
        look: lookFor(look, dark: dark),
        child: screen!,
      );
    },
    home: _Tabs(data: data),
  );
}

class _Tabs extends StatefulWidget {
  const _Tabs({required this.data});

  final MyMoney data;

  @override
  State<_Tabs> createState() => _TabsState();
}

class _TabsState extends State<_Tabs> {
  AppTab _tab = AppTab.home;
  ActivityChoice _activityStart = const ActivityChoice();

  void _open(String name) => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (page) => NotBuiltYet(name, onBack: () => Navigator.pop(page))),
  );

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    // Tells the phone to draw its clock and battery in a colour that can be read on our page.
    return AnnotatedRegion(
      value: look.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: ColoredBox(
        color: look.page,
        // Until the tablet screens are built, a wide window shows the phone layout in the middle.
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Stack(
              children: [
                Positioned.fill(
                  child: switch (_tab) {
                    AppTab.home => HomeScreen(
                      data: widget.data,
                      onOpen: _open,
                      onSeeActivity: (choice) => setState(() {
                        _activityStart = ActivityChoice.fromHome(choice);
                        _tab = AppTab.activity;
                      }),
                    ),
                    AppTab.activity => ActivityScreen(data: widget.data, start: _activityStart, onOpen: _open),
                    AppTab.accounts => NotBuiltYet(_tab.name),
                  },
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: BottomBar.spaceBelow(context),
                  child: BottomBar(
                    current: _tab,
                    onTab: (tab) => setState(() {
                      _activityStart = const ActivityChoice();
                      _tab = tab;
                    }),
                    onAdd: () => _open('Add an entry'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
