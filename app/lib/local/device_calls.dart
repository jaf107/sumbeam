import 'dart:convert';

import 'package:http/http.dart' as http;

import '../kept/phone_copy_kind.dart';
import '../loading/rows.dart';
import '../server/server_calls.dart';
import 'clean_up_on_device.dart';
import 'device_gmail.dart';
import 'device_rest.dart';
import 'device_sms.dart';
import 'device_tables.dart';
import 'save_on_device.dart';

/// Answers the app's calls on this device, in the shape our server answers them. Sign-in and the account still go to
/// the server. Everything else stays here, locked in the [PhoneCopy], and the server never sees it.
class DeviceCalls extends ServerCalls {
  DeviceCalls({
    required super.address,
    required super.publicKey,
    required super.kept,
    required this.copy,
    super.client,
    this._clock,
  }) : _http = client ?? http.Client();

  static const _name = 'device';

  final PhoneCopy copy;
  final http.Client _http;
  final DateTime Function()? _clock;

  Future<_Kept>? _opening;

  /// Reads what this device keeps, once. It starts empty for someone new, or for another person on this browser.
  Future<_Kept> _open() => _opening ??= () async {
    final person = (await super.get('/auth/v1/user') as Row)['id']! as String;
    final text = await copy.read(_name);
    final json = text == null ? null : jsonDecode(text) as Row;
    final kept = json != null && (json['tables'] as Row)['person'] == person
        ? _Kept(DeviceTables.fromJson(json['tables']! as Row, clock: _clock), json)
        : _Kept(DeviceTables(person: person, clock: _clock), {});
    // As the server's daily clean-up.
    final today = kept.tables.nowText().substring(0, 10);
    if (kept.state['cleanedOn'] != today) {
      cleanUpOnDevice(kept.tables);
      kept.state['cleanedOn'] = today;
      await _keep(kept);
    }
    return kept;
  }();

  Future<void> _keep(_Kept kept) => copy.write(_name, jsonEncode({...kept.state, 'tables': kept.tables.toJson()}));

  @override
  void forgetSignIn() {
    _opening = null;
    super.forgetSignIn();
  }

  @override
  Future<Object?> get(String path) => _answer('GET', path);

  @override
  Future<Object?> post(String path, [Object? body]) => _answer('POST', path, body ?? const {});

  Future<Object?> _answer(String method, String path, [Object? body]) async {
    final uri = Uri.parse(path);
    final where = uri.path;
    if (where.startsWith('/auth/') || where.startsWith('/functions/v1/account/')) {
      return method == 'GET' ? super.get(path) : super.post(path, body);
    }
    final kept = await _open();
    final asked = body is Row ? body : const <String, Object?>{};
    final Object? answer;
    if (where == '/rest/v1/rpc/save_changes') {
      saveOnDevice(kept.tables, (asked['changes']! as List).cast<Row>());
      answer = null;
    } else if (where.startsWith('/rest/v1/') && method == 'GET') {
      return answerRows(kept.tables, where.substring('/rest/v1/'.length), uri.queryParameters);
    } else if (where.startsWith('/functions/v1/gmail/')) {
      answer = await DeviceGmail(
        kept.tables,
        kept.state,
        this,
        _http,
      ).answer('$method ${where.substring('/functions/v1/gmail'.length)}', {...uri.queryParameters, ...asked});
    } else if (where == '/functions/v1/sms/paste') {
      answer = {'message': pasteSms(kept.tables, asked['text'])};
    } else if (where == '/functions/v1/sms/key' || where == '/functions/v1/sms/stop') {
      // ponytail: the Shortcut's SMS still land on the server, and the device doesn't fetch them yet (P19).
      return super.post(path, body);
    } else {
      // Nothing unknown goes to the server by mistake.
      throw const ServerSaidNo(404, 'not_found');
    }
    await _keep(kept);
    return answer;
  }

  /// For [DeviceGmail], which asks the server only to swap the Google key.
  Future<Object?> askServer(String path, Object body) => super.post(path, body);
}

class _Kept {
  _Kept(this.tables, Row state) : state = {...state}..remove('tables');

  final DeviceTables tables;

  /// Gmail's state and when the clean-up last ran.
  final Row state;
}

/// Thrown when a request makes no sense, as the server's 400.
const badRequest = ServerSaidNo(400, 'bad_request');
