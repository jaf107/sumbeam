import '../look/icons.dart';
import '../money/entry.dart';
import '../money/question.dart';

/// Words in a shop's name that say what it sells. They only choose what is offered first. The person decides.
final _hints = {
  'Food': RegExp(r'restaurant|cafe|coffee|grill|kitchen|bakery|food|pizza|burger|biryani|dine|sweets|kabab|tea\b'),
  'Health': RegExp(r'pharma|hospital|clinic|medic|diagnostic|dental|doctor|health|lab\b'),
  'Travel': RegExp(r'hotel|resort|airline|airways|\bair\b|travel|tour|visa'),
  'Transport': RegExp(r'uber|pathao|railway|\bbus\b|petrol|filling|fuel|cng|parking'),
  'Donation': RegExp(r'welfare|charity|foundation|trust fund|masjid|mosque|madrasa|orphan|zakat|sadaqah|donat'),
  'Learning': RegExp(r'school|college|universit|academy|\bexams?\b|course|book|education|\btest'),
  'Bills': RegExp(
    r'electric|desco|dpdc|wasa|\bgas\b|internet|telecom|broadband|recharge|insurance|utility|'
    r'\bfees?\b|charge|excise|maintenance',
  ),
  // Groceries for the home the person lives in are Household (T15), so a grocery shop or "mart" comes before Shopping.
  'Household': RegExp(r'grocer|supermarket|super ?shop|super ?store|(?<!s)mart\b|bazaa?r|furniture|hardware|home\b'),
  'Fun': RegExp(r'cinema|theatre|game|netflix|spotify|ticket'),
  'Shopping': RegExp(r'store|shop|fashion|mall|lifestyle|market'),
};

/// Null when the name says nothing.
String? guessCategory(String shop) {
  final name = shop.toLowerCase();
  return _hints.entries.where((hint) => hint.value.hasMatch(name)).firstOrNull?.key;
}

/// Six buttons for what a shop sells: five categories, with the [guessed] one first, and the rest behind "More".
List<Answer> shopAnswers(String entryId, {String? guessed}) {
  final change = EntryChange(entryId, isForShop: true);
  final first = {?guessed, 'Food', 'Shopping', 'Bills', 'Health', 'Transport'};
  return [
    for (final category in first.take(5))
      Answer(category, icon: iconForCategory(category), change: change).withCategory(category),
    Answer('More', icon: AppIcon.other, change: change, needs: Needs.category),
  ];
}
