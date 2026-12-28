import 'package:flutter/widgets.dart';

import '../entries/ask.dart';
import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/changes.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../money/trips.dart';
import '../shared/big_button.dart';
import '../shared/choice_sheet.dart';
import '../shared/day_sheet.dart';
import '../shared/detail_page.dart';
import '../shared/pick_box.dart';
import '../shared/pick_sheet.dart';
import '../shared/small_parts.dart';
import '../shared/tick_box.dart';

/// Puts one label on the payments of a trip: one foreign currency between two days. A payment that comes every month
/// starts unticked, since a subscription in dollars is no trip.
class LabelTripPage extends StatefulWidget {
  const LabelTripPage({super.key, this.trip});

  /// What to start with, such as the trip the Inbox asked about. The latest trip when left out.
  final Trip? trip;

  @override
  State<LabelTripPage> createState() => _LabelTripPageState();
}

class _LabelTripPageState extends State<LabelTripPage> {
  String? _currency;
  late DateTime _from;
  late DateTime _to;
  String? _label;

  /// What the person unticked, or ticked though it comes every month.
  final _flipped = <String>{};

  @override
  void initState() {
    super.initState();
    final money = MoneyScope.read(context).now;
    final trip = widget.trip ?? money.trips.firstOrNull;
    _currency = trip?.currency ?? money.foreignCurrencies.firstOrNull;
    _from = trip?.from ?? money.today;
    _to = trip?.to ?? money.today;
  }

  void _save(List<Entry> ticked) {
    final store = MoneyScope.read(context);
    final label = _label!;
    store.change(
      store.now.withLabelFor(ticked, label),
      notice: ticked.length == 1 ? '$label on 1 payment' : '$label on ${ticked.length} payments',
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final currency = _currency;
    if (currency == null) {
      return const DetailPage(title: 'Label a trip', subtitle: 'No payment was in another currency yet.');
    }
    final payments = money.spentIn(currency, _from, _to);
    bool isTicked(Entry entry) => money.isMonthly(entry) == _flipped.contains(entry.id);
    final ticked = [...payments.where(isTicked)];
    final label = _label;
    return DetailPage(
      title: 'Label a trip',
      children: [
        PickBox(
          label: 'Paid in',
          chosen: currencyName(currency),
          onTap: () => _chooseCurrency(money.foreignCurrencies),
        ),
        PickBoxes([
          PickBox(label: 'From', chosen: _from.shortName, onTap: () => _chooseDay(isFrom: true)),
          PickBox(label: 'To', chosen: _to.shortName, onTap: () => _chooseDay(isFrom: false)),
        ]),
        PickBox(
          label: 'Label',
          chosen: label ?? 'Choose',
          onTap: () => chooseLabel(context, chosen: label, onChoose: (one) => setState(() => _label = one)),
        ),
        if (payments.isEmpty)
          const ListCard(children: [CardHeading('No payments in these days')])
        else
          ListCard(
            children: [
              CardHeading('${payments.length} ${payments.length == 1 ? 'payment' : 'payments'}'),
              for (final (i, entry) in payments.indexed)
                ListRow(
                  picture: TickBox(isTicked(entry)),
                  name: entry.shownName,
                  detail: [
                    entry.day.shortName,
                    ?entry.foreign?.text,
                    if (money.isMonthly(entry)) 'every month',
                  ].join(', '),
                  amount: showTaka(entry.amount),
                  hasLine: i > 0,
                  onTap: () =>
                      setState(() => _flipped.contains(entry.id) ? _flipped.remove(entry.id) : _flipped.add(entry.id)),
                ),
            ],
          ),
        if (payments.any(money.isMonthly))
          Paragraph('A payment that comes every month starts unticked.', color: Look.of(context).quietInk),
        BigButton(
          ticked.length == 1 ? 'Label 1 payment' : 'Label ${ticked.length} payments',
          onTap: label == null || ticked.isEmpty ? null : () => _save(ticked),
        ),
      ],
    );
  }

  void _chooseCurrency(List<String> all) => showPicks(
    context,
    title: 'Paid in',
    choices: [
      for (final code in all)
        SheetChoice(
          name: currencyName(code),
          icon: AppIcon.cash,
          isChosen: code == _currency,
          onTap: () => setState(() => _currency = code),
        ),
    ],
  );

  void _chooseDay({required bool isFrom}) => showDays(
    context,
    today: MoneyScope.read(context).now.today,
    first: isFrom ? null : _from,
    chosen: isFrom ? _from : _to,
    onChoose: (day) => setState(() {
      if (isFrom) {
        _from = day;
        if (_to.isBefore(day)) _to = day;
      } else {
        _to = day;
      }
    }),
  );
}
