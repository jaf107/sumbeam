import 'dart:ui';

import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/my_money.dart';
import '../settings/settings_screen.dart';
import 'bottom_bar.dart';
import 'open_page.dart';
import 'room.dart';
import 'small_parts.dart';

/// A page that scrolls under the bottom bar. A slim line with [title] and [buttons] appears once its top is gone.
///
/// Flutter calls the pieces of a scrolling page "slivers". A long list as a sliver only builds the rows in sight.
class ScrollPage extends StatefulWidget {
  const ScrollPage({super.key, required this.title, required this.buttons, this.sides, required this.slivers});

  final String title;
  final Widget buttons;

  /// The space at the left and right. A list beside another page needs less than a page of its own.
  final double? sides;
  final List<Widget> slivers;

  @override
  State<ScrollPage> createState() => _ScrollPageState();
}

class _ScrollPageState extends State<ScrollPage> {
  bool _isScrolled = false;

  @override
  Widget build(BuildContext context) {
    final room = Room.of(context);
    final sides = widget.sides ?? room.sides;
    return Stack(
      children: [
        NotificationListener<ScrollUpdateNotification>(
          onNotification: (scroll) {
            final isScrolled = scroll.metrics.axis == Axis.vertical && scroll.metrics.pixels > 44;
            if (isScrolled != _isScrolled) setState(() => _isScrolled = isScrolled);
            return false;
          },
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(sides, pageTop(context) - 12, sides, pageBottom(context)),
                sliver: SliverMainAxisGroup(slivers: widget.slivers),
              ),
            ],
          ),
        ),
        // On a wide screen the menu says where you are, and it never scrolls away.
        if (_isScrolled && !room.isWide) _TopLine(title: widget.title, buttons: widget.buttons),
      ],
    );
  }
}

/// Inbox and settings, at the top of every tab. On a wide screen the menu has them.
class PageButtons extends StatelessWidget {
  const PageButtons({super.key, required this.data});

  final MyMoney data;

  @override
  Widget build(BuildContext context) {
    if (Room.of(context).isWide) return const SizedBox();
    final waiting = data.waitingInInbox;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        if (waiting > 0)
          SquareButton(
            icon: AppIcon.inbox,
            label: 'Inbox, $waiting waiting',
            count: waiting,
            onTap: () => openInbox(context),
          ),
        SquareButton(
          icon: AppIcon.person,
          label: 'Settings and your account',
          onTap: () => openPage(context, const SettingsScreen()),
        ),
      ],
    );
  }
}

/// Keeps the page's name or total, and the buttons, in reach once the top has scrolled away.
class _TopLine extends StatelessWidget {
  const _TopLine({required this.title, required this.buttons});

  final String title;
  final Widget buttons;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final line = Container(
      padding: EdgeInsets.fromLTRB(20, pageTop(context) - 10, 20, 8),
      decoration: BoxDecoration(
        color: look.topBar,
        border: Border(
          bottom: BorderSide(color: look.outline ?? look.line, width: look.outline == null ? 1 : 2),
        ),
      ),
      child: Row(
        children: [
          Expanded(child: Words(title, size: WordSize.sheet, heavy: true)),
          buttons,
        ],
      ),
    );
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: look.barIsGlass
          ? ClipRect(
              child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14), child: line),
            )
          : line,
    );
  }
}
