import '../money/my_money.dart';
import '../money/source.dart';
import '../notify/reminder_list.dart';
import '../settings/settings.dart';
import 'change.dart';

/// Finds what changed in the settings, the person's own categories and what each shop is.
List<Change> saveSettings(MyMoney before, MyMoney after, String now) {
  final (old, settings) = (before.settings, after.settings);
  final sms = after.sources.where((s) => s.kind == SourceKind.sms).firstOrNull?.state;
  final oldSms = before.sources.where((s) => s.kind == SourceKind.sms).firstOrNull?.state;
  final shops = {...before.learned.keys, ...after.learned.keys};
  return [
    if (!identical(old, settings) || sms != oldSms)
      Change.put('settings', {
        'theme': settings.look.name,
        // Not `.name`, because that is what the person reads.
        'light_or_dark': EnumName(settings.lightOrDark).name,
        'own_colours': {
          for (final MapEntry(key: look, value: hues) in settings.ownColours.entries)
            look.name: {'main': hues.main, 'income': hues.income, 'spending': hues.spending},
        },
        'own_income_kinds': settings.ownIncomeKinds,
        'own_labels': settings.ownLabels,
        'own_icons': {for (final MapEntry(:key, :value) in settings.ownIcons.entries) key: value.name},
        'ask_cash_weekly': settings.asksAboutCash,
        'ask_worth_monthly': settings.asksWorth,
        'notices': [for (final notice in settings.notices) notice.name],
        'summary_time': _clock(settings.asksAt),
        'not_monthly': settings.notMonthly.toList(),
        'not_trips': settings.notTrips.toList(),
        'not_quiet': settings.notQuiet.toList(),
        'salary_answered': settings.hasSaidSalary,
        'inbox_filters': [for (final filter in settings.inboxFilters) EnumName(filter).name],
        'logo_colours': EnumName(settings.logoColours).name,
        'sms': switch (sms) {
          null => null,
          SourceState.working || SourceState.stopped => 'working',
          SourceState.notSetUp => 'not_set_up',
          SourceState.turnedOff => 'turned_off',
        },
        // Choosing it in the app is the consent, and the page says what it is used for.
        if (settings.interestIs != old.interestIs) ...{
          'money_style': switch (settings.interestIs) {
            InterestIs.givenAway => 'halal',
            InterestIs.income => 'regular',
            null => null,
          },
          'money_style_consent_at': settings.interestIs == null ? null : now,
        },
      }),
    for (final name in settings.ownCategories)
      if (!old.ownCategories.contains(name)) Change.put('categories', {'name': name, 'hidden': false}),
    for (final name in old.ownCategories)
      if (!settings.ownCategories.contains(name)) Change.put('categories', {'name': name, 'hidden': true}),
    for (final shop in shops)
      if (before.learned[shop] != after.learned[shop])
        if (after.learned[shop] case final category?)
          Change.put('shops', {'name': shop.toUpperCase(), 'category': category})
        else
          Change.delete('shops', {'name': shop.toUpperCase()}),
  ];
}

/// "9:00 pm" becomes "21:00:00".
String _clock(String time) {
  final (hour, minute) = clockTime(time);
  return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}:00';
}
