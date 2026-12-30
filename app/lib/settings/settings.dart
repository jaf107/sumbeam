import '../look/icons.dart';
import '../look/looks.dart';
import '../look/service_logo.dart';

enum LightOrDark {
  phone('Same as phone', 'same as phone'),
  light('Light', 'light'),
  dark('Dark', 'dark');

  const LightOrDark(this.name, this.inSentence);

  final String name;
  final String inSentence;
}

/// What Sumbeam may send a notification about. The page shows four switches: bills (`cardBill` and `otherBill` together),
/// late money, the Inbox and a bank that goes quiet. The others are kept for later.
enum NoticeAbout { questions, expectedMoney, cardBill, otherBill, cardFee, biggestDay, week, bankQuiet }

/// A way to sign in. Each one opens the same account.
enum SignIn {
  apple('Apple'),
  google('Google'),
  email('Email');

  const SignIn(this.name);

  final String name;

  /// Its own icon. Null for email, which belongs to no company, and for Apple until the iPhone app has it.
  ServiceLogo? get logo => this == google ? ServiceLogo.google : null;

  /// What our server calls it, such as "google".
  String get key => EnumName(this).name;
}

/// What the Inbox can be narrowed down to. Each person chooses which of these stand at its top.
enum InboxFilter {
  account('Account'),
  moneyOut('Money out'),
  moneyIn('Money in'),
  transfers('Transfers'),
  large('Over ৳5,000'),
  lastWeek('Last 7 days');

  const InboxFilter(this.name);

  final String name;
}

/// The colours the logos of banks, cards and MFS are shown in.
enum LogoColours {
  theirOwn('Their own', 'Logos in their own colours'),
  theme('My theme', 'Logos in your theme’s colours'),
  chosen('I choose', 'Logos in colours you chose');

  const LogoColours(this.name, this.inWords);

  final String name;
  final String inWords;
}

/// What happens to interest a bank adds.
enum InterestIs {
  /// Halal: kept apart until the person gives it away.
  givenAway,

  /// Regular: income like any other.
  income,
}

/// Everything the person chose under Settings.
class Settings {
  const Settings({
    this.look = LookName.sumbeam,
    this.lightOrDark = LightOrDark.phone,
    this.ownColours = const {},
    this.asksAboutCash = true,
    this.asksWorth = true,
    this.ownCategories = const [],
    this.ownIncomeKinds = const [],
    this.ownLabels = const [],
    this.ownIcons = const {},
    this.notices = const {
      NoticeAbout.questions,
      NoticeAbout.expectedMoney,
      NoticeAbout.cardBill,
      NoticeAbout.otherBill,
      NoticeAbout.cardFee,
      NoticeAbout.biggestDay,
    },
    this.asksAt = '9:00 pm',
    this.signIns = const {},
    this.interestIs,
    this.notMonthly = const {},
    this.notTrips = const {},
    this.notQuiet = const {},
    this.hasSaidSalary = false,
    this.inboxFilters = const {InboxFilter.account, InboxFilter.moneyOut, InboxFilter.moneyIn, InboxFilter.transfers},
    this.logoColours = LogoColours.theirOwn,
  });

  final LookName look;
  final LightOrDark lightOrDark;

  /// Each theme keeps its own changed colours.
  final Map<LookName, Hues> ownColours;
  final bool asksAboutCash;
  final bool asksWorth;
  final List<String> ownCategories;

  /// Kinds of money in the person added.
  final List<String> ownIncomeKinds;
  final List<String> ownLabels;

  /// The icon of each category, kind and label the person added, by its name.
  final Map<String, AppIcon> ownIcons;
  final Set<NoticeAbout> notices;
  final String asksAt;

  /// The ways that are connected, each with its address when we know it.
  final Map<SignIn, String> signIns;

  /// Null until the person chooses. Interest counts as income for now.
  final InterestIs? interestIs;

  /// Payments the person said are no monthly bill, by name. Sumbeam doesn't ask about them again.
  final Set<String> notMonthly;

  /// Trips the person said weren't trips, by `Trip.key`, so the Inbox doesn't ask again.
  final Set<String> notTrips;

  /// Quiet banks the person answered, by `Quiet.id`, or with `@` and the day of the last message. See `quiet.dart`.
  /// Also a card's limit question after "Stop asking", by its id. See `limit_gap_question.dart`.
  final Set<String> notQuiet;

  /// The person said when their salary comes, or that it isn't fixed.
  final bool hasSaidSalary;
  final Set<InboxFilter> inboxFilters;
  final LogoColours logoColours;

  bool get isHalal => interestIs == InterestIs.givenAway;

  Settings copyWith({
    LookName? look,
    LightOrDark? lightOrDark,
    Map<LookName, Hues>? ownColours,
    bool? asksAboutCash,
    bool? asksWorth,
    List<String>? ownCategories,
    List<String>? ownIncomeKinds,
    List<String>? ownLabels,
    Map<String, AppIcon>? ownIcons,
    Set<NoticeAbout>? notices,
    String? asksAt,
    Map<SignIn, String>? signIns,
    InterestIs? interestIs,
    Set<String>? notMonthly,
    Set<String>? notTrips,
    Set<String>? notQuiet,
    bool? hasSaidSalary,
    Set<InboxFilter>? inboxFilters,
    LogoColours? logoColours,
  }) => Settings(
    look: look ?? this.look,
    lightOrDark: lightOrDark ?? this.lightOrDark,
    ownColours: ownColours ?? this.ownColours,
    asksAboutCash: asksAboutCash ?? this.asksAboutCash,
    asksWorth: asksWorth ?? this.asksWorth,
    ownCategories: ownCategories ?? this.ownCategories,
    ownIncomeKinds: ownIncomeKinds ?? this.ownIncomeKinds,
    ownLabels: ownLabels ?? this.ownLabels,
    ownIcons: ownIcons ?? this.ownIcons,
    notices: notices ?? this.notices,
    asksAt: asksAt ?? this.asksAt,
    signIns: signIns ?? this.signIns,
    interestIs: interestIs ?? this.interestIs,
    notMonthly: notMonthly ?? this.notMonthly,
    notTrips: notTrips ?? this.notTrips,
    notQuiet: notQuiet ?? this.notQuiet,
    hasSaidSalary: hasSaidSalary ?? this.hasSaidSalary,
    inboxFilters: inboxFilters ?? this.inboxFilters,
    logoColours: logoColours ?? this.logoColours,
  );
}
