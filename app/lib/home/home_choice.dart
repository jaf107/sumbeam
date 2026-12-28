import '../money/entry.dart';

enum MoneyView { spent, income, both }

enum Period { month, sevenDays, thirtyDays }

/// Something the person tapped to see less at once. The last one is undone by the back arrow.
sealed class Filter {
  const Filter();
}

class OnDay extends Filter {
  const OnDay(this.day);
  final DateTime day;
}

class InCategory extends Filter {
  const InCategory(this.name);
  final String name;
}

class AtShop extends Filter {
  const AtShop(this.name);
  final String name;
}

/// The tile that gathers everything too small for its own tile, such as "3 more".
class SmallerOnes extends Filter {
  const SmallerOnes(this.names, {required this.areShops});
  final List<String> names;
  final bool areShops;
}

/// What the person chose to look at on Home. It never changes: each tap makes a new one.
class HomeChoice {
  const HomeChoice({this.view = MoneyView.spent, this.period = Period.month, this.filters = const []});

  final MoneyView view;
  final Period period;
  final List<Filter> filters;

  DateTime? get day => filters.whereType<OnDay>().firstOrNull?.day;
  String? get category => filters.whereType<InCategory>().firstOrNull?.name;
  String? get shop => filters.whereType<AtShop>().firstOrNull?.name;
  SmallerOnes? get smallerOnes => filters.whereType<SmallerOnes>().lastOrNull;

  HomeChoice withFilter(Filter filter) => _copy(filters: [...filters, filter]);
  HomeChoice oneStepBack() => _copy(filters: filters.sublist(0, filters.length - 1));

  /// A second day replaces the first.
  HomeChoice onDay(DateTime day) => this.day == null
      ? withFilter(OnDay(day))
      : _copy(filters: [for (final filter in filters) filter is OnDay ? OnDay(day) : filter]);

  /// Keeps the day but drops the category, because spending and income have different ones.
  HomeChoice withView(MoneyView view) => _copy(view: view, filters: filters.whereType<OnDay>().toList());

  /// Drops the day, because it may be outside the new period.
  HomeChoice withPeriod(Period period) => _copy(period: period, filters: filters.where((f) => f is! OnDay).toList());

  HomeChoice _copy({MoneyView? view, Period? period, List<Filter>? filters}) =>
      HomeChoice(view: view ?? this.view, period: period ?? this.period, filters: filters ?? this.filters);

  /// Whether an entry passes every filter except the day.
  bool matches(Entry entry) =>
      (category == null || groupOf(entry) == category) &&
      (shop == null || entry.shownName == shop) &&
      filters.whereType<SmallerOnes>().every((f) => f.names.contains(f.areShops ? entry.shownName : groupOf(entry)));
}

/// Spending is grouped by category, income by who it came from.
String groupOf(Entry entry) => entry.kind == EntryKind.income ? entry.name : entry.category;
