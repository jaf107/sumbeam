import '../look/icons.dart';

/// What spending can be for. `iconForCategory` in entry.dart has an icon for each.
const categories = [
  'Food', 'Shopping', 'Bills', 'Transport', 'Health', 'Household', //
  'Fun', 'Gifts', 'Family', 'Learning', 'Travel', 'Donation', 'Other',
];

/// What goes in each category, in a few words, shown under its name (T15 in docs/product/requirements.md).
const categoryHelp = {
  'Food': 'Eating out',
  'Shopping': 'Things for you',
  'Bills': 'Bank fees, phone',
  'Transport': 'Rides, fuel',
  'Health': 'Doctor, medicine',
  'Household': 'Home groceries',
  'Fun': 'Films, games',
  'Gifts': 'For a person',
  'Family': 'Relatives elsewhere',
  'Learning': 'Courses, books',
  'Travel': 'Trips, hotels',
  'Donation': 'Charity, zakat',
  'Other': 'Anything else',
};

/// What kind of money can come in, each with its icon. An income entry without a name of its own is called this.
const incomeKinds = {
  'Salary': AppIcon.work,
  'Side income': AppIcon.plus,
  'Gift': AppIcon.gift,
  'From a friend': AppIcon.person,
  'Family': AppIcon.people,
  'Bonus': AppIcon.ticket,
  'Rent': AppIcon.home,
  'Sold something': AppIcon.shopping,
  'Insurance claim': AppIcon.heart,
  'Scholarship': AppIcon.book,
  'Refund': AppIcon.back,
  'Interest': AppIcon.chart,
  'Other': AppIcon.other,
};

/// What each kind of money in is, in a few words, shown under its name (T5, in T15's style).
const incomeKindHelp = {
  'Salary': 'From your job',
  'Side income': 'Freelance, tuition',
  'Gift': 'Given to you',
  'From a friend': 'Sent by a friend',
  'Family': 'From relatives',
  'Bonus': 'Extra pay from work',
  'Rent': 'From a tenant',
  'Sold something': 'Your things, sold',
  'Insurance claim': 'Paid by an insurer',
  'Scholarship': 'For your studies',
  'Refund': 'Money back',
  'Interest': 'From a bank',
  'Other': 'Anything else',
};

/// The icons a person can give to what they add.
const iconsToPick = [
  AppIcon.heart, AppIcon.book, AppIcon.home, AppIcon.car, AppIcon.gift, AppIcon.pin, //
  AppIcon.work, AppIcon.people, AppIcon.ticket, AppIcon.food, AppIcon.shopping, AppIcon.tag,
];
