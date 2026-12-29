import '../look/icons.dart';
import '../look/looks.dart';
import '../money/categories.dart' as built_in;
import '../settings/settings.dart';
import 'rows.dart';

/// Turns the settings row into what the person chose. Someone new has no row yet and gets the usual choices.
Settings readSettings(Tables tables) {
  final signIns = {
    for (final row in tables.signIns)
      ?SignIn.values.asNameMap()[row.text('provider')]: (row['identity_data'] as Row?)?.text('email') ?? '',
  };
  final ownCategories = [
    for (final row in tables['categories'])
      if (!row.yes('hidden') && !built_in.categories.contains(row.text('name'))) row.text('name'),
  ];
  final row = tables['settings'].firstOrNull;
  final usual = Settings(signIns: signIns, ownCategories: ownCategories);
  if (row == null) return usual;
  return Settings(
    signIns: signIns,
    ownCategories: ownCategories,
    look: LookName.values.asNameMap()[row.text('theme')] ?? LookName.sumbeam,
    lightOrDark: LightOrDark.values.asNameMap()[row.text('light_or_dark')] ?? LightOrDark.phone,
    ownColours: {
      for (final MapEntry(:key, :value) in (row['own_colours'] as Row? ?? const {}).entries)
        if ((LookName.values.asNameMap()[key], value) case (
          final look?,
          {'main': final num main, 'income': final num income, 'spending': final num spending},
        ))
          look: Hues(main: main.toDouble(), income: income.toDouble(), spending: spending.toDouble()),
    },
    ownIncomeKinds: row.list('own_income_kinds'),
    ownLabels: row.list('own_labels'),
    ownIcons: {
      for (final MapEntry(:key, :value) in (row['own_icons'] as Row? ?? const {}).entries)
        key: ?AppIcon.values.asNameMap()[value],
    },
    asksAboutCash: row.yes('ask_cash_weekly'),
    asksWorth: row.yes('ask_worth_monthly'),
    notices: {for (final name in row.list('notices')) ?NoticeAbout.values.asNameMap()[name]},
    asksAt: _clock(row.text('summary_time')),
    interestIs: switch (row.textOrNull('money_style')) {
      'halal' => InterestIs.givenAway,
      'regular' => InterestIs.income,
      _ => null,
    },
    notMonthly: row.list('not_monthly').toSet(),
    notTrips: row.list('not_trips').toSet(),
    notQuiet: row.list('not_quiet').toSet(),
    hasSaidSalary: row.yes('salary_answered'),
    inboxFilters: row['inbox_filters'] == null
        ? usual.inboxFilters
        : {for (final name in row.list('inbox_filters')) ?InboxFilter.values.asNameMap()[name]},
    logoColours: LogoColours.values.asNameMap()[row.textOrNull('logo_colours')] ?? LogoColours.theirOwn,
  );
}

/// "20:00:00" becomes "8:00 pm".
String _clock(String time) {
  final parts = time.split(':');
  final hour = int.tryParse(parts.first) ?? 20;
  final minutes = parts.elementAtOrNull(1) ?? '00';
  return '${hour % 12 == 0 ? 12 : hour % 12}:$minutes ${hour < 12 ? 'am' : 'pm'}';
}
