import '../look/icons.dart';

/// What spending can be for. `iconForCategory` in entry.dart has an icon for each.
const categories = [
  'Food', 'Shopping', 'Bills', 'Transport', 'Health', 'Household', //
  'Fun', 'Gifts', 'Family', 'Learning', 'Travel', 'Donation', 'Other',
];

/// What kind of money can come in, each with its icon. An income entry without a name of its own is called this.
const incomeKinds = {
  'Salary': AppIcon.work,
  'Gift': AppIcon.gift,
  'From a friend': AppIcon.person,
  'Family': AppIcon.people,
  'Bonus': AppIcon.ticket,
  'Rent': AppIcon.home,
  'Sold something': AppIcon.shopping,
  'Refund': AppIcon.back,
  'Interest': AppIcon.chart,
  'Other': AppIcon.other,
};

/// The icons a person can give to what they add.
const iconsToPick = [
  AppIcon.heart, AppIcon.book, AppIcon.home, AppIcon.car, AppIcon.gift, AppIcon.pin, //
  AppIcon.work, AppIcon.people, AppIcon.ticket, AppIcon.food, AppIcon.shopping, AppIcon.tag,
];
