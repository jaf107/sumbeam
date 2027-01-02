/// Names for accounts, from who writes about them.
library;

import 'names.dart';

/// Bank names by the part of the address after the @, because one bank writes from several addresses.
typedef BankNames = Map<String, String>;

String domainOf(String sender) => sender.split('@').last.toLowerCase();

/// A first name for an account: "alerts@samplebank.com.bd" is "Samplebank", unless its emails carry a name.
String nameFor(String sender, {bool isCard = false, BankNames banks = const {}}) {
  final bank = sender.contains('@') ? banks[domainOf(sender)] : null;
  final name = bank != null && bank.isNotEmpty ? bank : _nameFromAddress(sender);
  return isCard ? '$name card' : name;
}

String _nameFromAddress(String sender) {
  final at = sender.split('@');
  final parts = (at.length > 1 ? at[1] : '').split('.');
  // Country endings come in two parts, such as com.bd.
  final endings = parts.last.length == 2 && parts.length > 2 ? 2 : 1;
  final place = parts.length - 1 - endings;
  final found = place >= 0 ? parts[place] : '';
  final word = found.isNotEmpty ? found : (sender.isNotEmpty ? sender : 'New account');
  // A sender such as "bKash" is spelled as the company likes it, but the domain never is.
  if (!sender.contains('@')) return word;
  return word.length <= 4 ? word.toUpperCase() : word[0].toUpperCase() + word.substring(1);
}

/// What each bank calls itself in its emails. The shortest name wins, because the others add an app or a department.
BankNames bankNames(Iterable<({String sender, String name})> named) {
  final sorted = [...named]
    ..sort((a, b) => a.name.length - b.name.length != 0 ? a.name.length - b.name.length : _byLetters(a.name, b.name));
  final names = <String, String>{};
  for (final (:sender, :name) in sorted) {
    names.putIfAbsent(domainOf(sender), () => withoutShouting(name));
  }
  return names;
}

/// Like JavaScript's localeCompare for plain names: letters first, then a small letter before a capital one.
int _byLetters(String a, String b) {
  final letters = a.toLowerCase().compareTo(b.toLowerCase());
  return letters != 0 ? letters : b.compareTo(a);
}

/// Accounts that still have the name Sumbeam made from an address get the bank's own name. A name the person chose
/// stays, so [firstName] set means the person named it.
List<({String id, String name})> betterAccountNames(
  Iterable<({String id, String name, String? firstName, List<String> tails})> accounts,
  BankNames banks,
) {
  if (banks.isEmpty) return [];
  final taken = {for (final a in accounts) a.name.toLowerCase()};
  final better = <({String id, String name})>[];
  for (final account in accounts) {
    if (account.firstName != null) continue;
    for (final MapEntry(key: domain, value: bank) in banks.entries) {
      final made = nameFor('@$domain');
      // Or the bank's own name in capitals, as it was used before they were taken out. Digits show it came from messages.
      final was = [
        made,
        if (account.tails.isNotEmpty) bank.toUpperCase(),
      ].where((was) => was != bank && account.name.startsWith(was)).firstOrNull;
      if (was == null) continue;
      // The app adds "card", and the last digits or a number when two would be called the same.
      final rest = account.name.substring(was.length);
      if (!_madeEnding.hasMatch(rest)) continue;
      var name = bank + rest;
      bool isTaken() => name.toLowerCase() != account.name.toLowerCase() && taken.contains(name.toLowerCase());
      if (isTaken() && account.tails.isNotEmpty) name += ' ${account.tails.first}';
      if (isTaken()) break;
      taken.add(name.toLowerCase());
      better.add((id: account.id, name: name));
      break;
    }
  }
  return better;
}

final _madeEnding = RegExp(r'^(?: card)?(?: \d+)?$');
