import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import 'page_frame.dart';
import 'room.dart';

/// A page about one thing among several, such as one entry. Two of them are the same page when [one] is the same.
abstract interface class AboutOne {
  Object get one;
}

/// A list on the left, and on the right the page of the row that was chosen. A phone only shows the list.
class SplitPage extends StatefulWidget {
  const SplitPage({super.key, required this.list, required this.first});

  final Widget list;

  /// What is open before the person chooses. Null when there is nothing in the list.
  final Widget? Function(MyMoney money) first;

  /// Whether [context] belongs to the page on the right.
  static bool isBeside(BuildContext context) =>
      context.findAncestorStateOfType<_SplitPageState>() != null && Room.of(context).isWide;

  /// Lets the page on the right make place for the next one, whose row then stands out.
  static void openNext(BuildContext context, Widget page) =>
      context.findAncestorStateOfType<_SplitPageState>()!._open(page);

  @override
  State<SplitPage> createState() => _SplitPageState();
}

class _SplitPageState extends State<SplitPage> {
  /// Keeps the list as it was, such as its search, when the window becomes wide or narrow.
  final _list = GlobalKey();
  final _pages = GlobalKey<NavigatorState>();
  late final _closing = _Closing(() => _show(null));
  Widget? _opened;

  void _show(Widget? page) {
    if (mounted) setState(() => _opened = page);
  }

  /// Takes the place of everything that is open on the right.
  void _open(Widget page) {
    _pages.currentState!.pushAndRemoveUntil(instantRoute((_) => TopPage(child: page)), (route) => route.isFirst);
    _show(page);
  }

  /// Something is always open. After deleting an entry, that is the first one again.
  void _fill(Widget? first) {
    if (_opened != null || first == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _opened == null && _pages.currentState != null) _open(first);
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = KeyedSubtree(key: _list, child: widget.list);
    if (!Room.of(context).isWide) {
      _opened = null;
      return list;
    }
    final first = widget.first(MoneyScope.of(context).now);
    _fill(first);
    return LayoutBuilder(
      builder: (context, space) => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: (space.maxWidth * 0.45).clamp(280, 460),
            child: Beside(opened: _opened, open: _open, child: list),
          ),
          Container(width: 1, color: Look.of(context).line),
          Expanded(
            // Without this, Android's back button would wait for the right side and never leave the app.
            child: NotificationListener<NavigationNotification>(
              onNotification: (_) => true,
              child: PagesBeside(
                child: Navigator(
                  key: _pages,
                  // Typing in the search box goes on while a page opens.
                  requestFocus: false,
                  observers: [_closing],
                  onGenerateRoute: (_) => instantRoute((_) => _Nothing(isEmpty: first == null)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A page that is there at once, because on a wide screen only a part of it changes.
Route<void> instantRoute(WidgetBuilder page) => PageRouteBuilder(
  transitionDuration: Duration.zero,
  reverseTransitionDuration: Duration.zero,
  pageBuilder: (context, _, _) => page(context),
);

/// Around the list on the left: opens pages on the right, and knows which one is open.
class Beside extends InheritedWidget {
  const Beside({super.key, required this.opened, required this.open, required super.child});

  final Widget? opened;
  final ValueChanged<Widget> open;

  static Beside? read(BuildContext context) => context.getInheritedWidgetOfExactType<Beside>();

  /// Whether [page] is open beside the list that asks. Its row then stands out.
  static bool isOpen(BuildContext context, Widget page) {
    final opened = context.dependOnInheritedWidgetOfExactType<Beside>()?.opened;
    if (opened == null || opened.runtimeType != page.runtimeType) return false;
    return page is! AboutOne || (opened as AboutOne).one == (page as AboutOne).one;
  }

  @override
  bool updateShouldNotify(Beside old) => old.opened != opened;
}

/// Around pages that have something beside them. A page hides what is under it from screen readers, and without
/// this it would hide the menu and the list too.
class PagesBeside extends StatelessWidget {
  const PagesBeside({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Semantics(container: true, explicitChildNodes: true, child: TopPage(isTop: false, child: child));
}

/// Marks a page that was opened from the menu or from a list beside it. There is nothing to go back to.
class TopPage extends InheritedWidget {
  const TopPage({super.key, this.isTop = true, required super.child});

  /// Off for the pages inside another page's right side, until one of them says otherwise.
  final bool isTop;

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<TopPage>()?.isTop ?? false;

  @override
  bool updateShouldNotify(TopPage old) => old.isTop != isTop;
}

/// Notices when the page on the right closes itself, such as after "Delete this entry".
class _Closing extends NavigatorObserver {
  _Closing(this.onClosed);

  final VoidCallback onClosed;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute?.isFirst ?? false) onClosed();
  }
}

class _Nothing extends StatelessWidget {
  const _Nothing({required this.isEmpty});

  final bool isEmpty;

  @override
  Widget build(BuildContext context) => PageFrame(
    child: isEmpty
        ? Center(child: Words('Nothing to open yet', color: Look.of(context).quietInk))
        : const SizedBox.expand(),
  );
}
