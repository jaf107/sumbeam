import '../money/days.dart';

/// A phone or computer where the account is open.
class SignedInPhone {
  const SignedInPhone({required this.id, required this.name, required this.lastUsed, this.isThis = false});

  final String id;

  /// Such as "iPhone" or "Mac". The server knows no more than that.
  final String name;
  final DateTime lastUsed;

  /// The one in the person's hand.
  final bool isThis;

  String whenUsed(DateTime today) => switch (today.difference(lastUsed).inDays) {
    _ when isThis => 'This one, in use now',
    <= 0 => 'Used today',
    1 => 'Used yesterday',
    _ => 'Last used ${lastUsed.longName}',
  };
}
