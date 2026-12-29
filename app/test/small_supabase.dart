import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/server/server_calls.dart';

/// Our real tables and server functions, running on this machine. See `dev/small_supabase.ts` in the main folder.
class SmallSupabase {
  SmallSupabase._(this._process, this.address);

  /// Starts on a free port, so two test runs on one machine never meet.
  static Future<SmallSupabase> start() async {
    final process = await Process.start('node', ['../dev/small_supabase.ts']);
    process.stderr.transform(utf8.decoder).listen(printOnFailure);
    final ready = await process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .firstWhere((line) => line.startsWith('ready '));
    return SmallSupabase._(process, 'http://127.0.0.1:${ready.substring(6)}');
  }

  final Process _process;
  final String address;

  ServerCalls calls({KeptOnPhone? kept, http.Client? client}) => ServerCalls(
    address: address,
    publicKey: 'public',
    kept: kept ?? (KeptWhileOpen()..write('sign-in', 'long')),
    client: client,
  );

  /// Makes rows that a real server would have made from messages, or looks into the tables.
  Future<List<Map<String, Object?>>> sql(String text) async {
    final answer = await http.post(Uri.parse('$address/test/sql'), body: jsonEncode({'sql': text}));
    expect(answer.statusCode, 200, reason: answer.body);
    return (jsonDecode(answer.body) as List).cast();
  }

  Future<void> stop() async {
    _process.kill();
    await _process.exitCode;
  }
}
