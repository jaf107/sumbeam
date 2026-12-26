/// Choosing a passcode: six digits, then the same six again. Only the rules are here, so tests can check them alone.
class PasscodeSoFar {
  const PasscodeSoFar({this.typed = '', this.first, this.problem});

  static const length = 6;

  final String typed;

  /// What was typed the first time. Null until then.
  final String? first;

  /// Why the person has to start again.
  final String? problem;

  bool get isFull => typed.length == length;

  /// Both times the same, so it can be saved.
  bool get isDone => isFull && typed == first;

  PasscodeSoFar plus(String digit) => isFull ? this : PasscodeSoFar(typed: typed + digit, first: first);

  PasscodeSoFar get erased =>
      typed.isEmpty ? this : PasscodeSoFar(typed: typed.substring(0, typed.length - 1), first: first);

  /// What comes after six digits: once more, or again from the start.
  PasscodeSoFar get next {
    if (first == null) {
      return isEasyToGuess(typed)
          ? const PasscodeSoFar(problem: 'That one is easy to guess. Choose another.')
          : PasscodeSoFar(first: typed);
    }
    return isDone ? this : const PasscodeSoFar(problem: 'Those two didn’t match. Start again with a new one.');
  }
}

/// One digit six times, or digits that count up or down, such as 111111 and 123456.
bool isEasyToGuess(String passcode) {
  final digits = [for (final unit in passcode.codeUnits) unit - 48];
  final steps = {for (var i = 1; i < digits.length; i++) (digits[i] - digits[i - 1]) % 10};
  return steps.length == 1 && const {0, 1, 9}.contains(steps.single);
}
