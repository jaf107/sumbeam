import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/widgets.dart';

import 'kept_on_phone.dart';

/// Keeps Sumbeam closed until the person types their passcode. Nobody has one unless they turned the lock on.
///
/// It covers the screen for someone else who picks up an open phone or computer. It isn't what keeps the entries safe:
/// that is the sign-in, and the locked copy in `kept/`.
///
/// The passcode itself is never saved, only a slow one-way sum of it. Because six digits are few, five wrong tries
/// end the sign-in, and only signing in again opens Sumbeam.
class Lock extends ChangeNotifier {
  Lock(this._kept, {this.rounds = 600000}) : _isLocked = _kept.read(_sumName) != null {
    // The setup used to ask everyone for a passcode. Those don't lock anything any more.
    ['passcode', 'passcode-salt', 'wrong-passcodes'].forEach(_kept.remove);
  }

  static const mostTries = 5;
  static const _sumName = 'lock-passcode';
  static const _saltName = 'lock-salt';
  static const _wrongName = 'lock-wrong';

  final KeptOnPhone _kept;

  /// Where this device keeps small things, also for the way back in (`recovery/`).
  KeptOnPhone get kept => _kept;

  /// How often the sum is repeated. More is slower for someone who tries every passcode.
  final int rounds;

  bool _isLocked;
  bool get isLocked => _isLocked;

  bool get hasPasscode => _kept.read(_sumName) != null;

  Future<void> choose(String passcode) async {
    final salt = SecretKeyData.random(length: 16).bytes;
    final sum = await _sum(passcode, salt);
    _kept
      ..write(_saltName, base64Encode(salt))
      ..write(_sumName, sum)
      ..remove(_wrongName);
    notifyListeners();
  }

  void close() {
    if (!hasPasscode || _isLocked) return;
    _isLocked = true;
    notifyListeners();
  }

  /// How many tries are left. Null when it opened.
  Future<int?> open(String passcode) async {
    // Counted before checking, so closing the app in between doesn't give a free try.
    final wrong = (int.tryParse(_kept.read(_wrongName) ?? '') ?? 0) + 1;
    if (wrong > mostTries) return 0;
    _kept.write(_wrongName, '$wrong');
    if (await _sum(passcode, base64Decode(_kept.read(_saltName)!)) != _kept.read(_sumName)) return mostTries - wrong;
    _kept.remove(_wrongName);
    _isLocked = false;
    notifyListeners();
    return null;
  }

  /// After signing out, or when the person turns the lock off, there is nothing left to lock.
  void forget() {
    for (final name in [_sumName, _saltName, _wrongName]) {
      _kept.remove(name);
    }
    _isLocked = false;
    notifyListeners();
  }

  Future<String> _sum(String passcode, List<int> salt) async {
    final slow = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: rounds, bits: 256);
    final key = await slow.deriveKeyFromPassword(password: passcode, nonce: salt);
    return base64Encode(await key.extractBytes());
  }
}

/// Lets Settings turn the lock on and off. Pages below it are drawn again when that changes.
class LockScope extends InheritedNotifier<Lock> {
  const LockScope({super.key, required Lock lock, required super.child}) : super(notifier: lock);

  static Lock of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<LockScope>()!.notifier!;
}
