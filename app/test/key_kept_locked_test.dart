import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/lock/key_kept_locked.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/recovery/locked_key.dart';

/// The browser's storage, which any script on the page could read.
class _Storage extends KeptWhileOpen {
  final all = <String, String>{};

  @override
  String? read(String name) => all[name];

  @override
  void write(String name, String value) => all[name] = value;

  @override
  void remove(String name) => all.remove(name);
}

/// Stands in for the browser's own key, which can't be read out.
Future<String> _lock(String key) async => 'locked ${key.split('').reversed.join()}';
Future<String?> _open(String locked) async =>
    locked.startsWith('locked ') ? locked.substring(7).split('').reversed.join() : null;

Future<KeyKeptLocked> _kept(KeptOnPhone storage, {bool browserLostItsKey = false}) =>
    KeyKeptLocked.open(storage, lock: _lock, open: browserLostItsKey ? (_) async => null : _open);

void main() {
  test('the data key is stored only locked, and reads back after a restart', () async {
    final storage = _Storage();
    final kept = await _kept(storage);
    final key = dataKeyIn(kept);
    kept.write('signed-in', 'yes');
    await kept.saved();
    expect(storage.all.values.join(), isNot(contains(kept.read(dataKeyName))));
    expect(storage.all['signed-in'], 'yes');
    expect(dataKeyIn(await _kept(storage)), key);
  });

  test('a key an older Sumbeam kept plain is locked on the first open, and not lost', () async {
    final storage = _Storage()..all['data-key'] = 'the old key';
    final kept = await _kept(storage);
    expect(kept.read(dataKeyName), 'the old key');
    expect(storage.all, {lockedDataKeyName: 'locked yek dlo eht'});
    expect((await _kept(storage)).read(dataKeyName), 'the old key');
  });

  test('when the browser loses its key, no new data key is made over the locked one', () async {
    final storage = _Storage();
    final first = await _kept(storage);
    dataKeyIn(first);
    await first.saved();
    final kept = await _kept(storage, browserLostItsKey: true);
    expect(() => dataKeyIn(kept), throwsStateError);
  });

  test('a removed data key is removed from the storage too', () async {
    final storage = _Storage();
    final kept = await _kept(storage)
      ..write(dataKeyName, 'a key')
      ..remove(dataKeyName);
    await kept.saved();
    expect(kept.read(dataKeyName), isNull);
    expect(storage.all, isEmpty);
  });
}
