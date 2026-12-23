import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:melfi/data/sync/sync_server.dart';

/// Calls the functions in a Postgres as one signed-in user, without the API in
/// between: a psql that stays open, one transaction per call.
class PsqlSession {
  PsqlSession._(this._process)
    : _lines = StreamIterator(
        _process.stdout.transform(utf8.decoder).transform(const LineSplitter()),
      );

  final Process _process;
  final StreamIterator<String> _lines;

  static Future<PsqlSession> open(
    String psql,
    String database,
    String user,
  ) async {
    final process = await Process.start(
      psql,
      ['-X', '-q', '-At', '-d', database],
      environment: const {'PGCLIENTENCODING': 'UTF8'},
    );
    // Errors show as their state on stdout; their text is not needed.
    unawaited(process.stderr.drain<void>());
    final session = PsqlSession._(process);
    session._write(
      'set role authenticated;\n'
      'set request.jwt.claims = '
      '${_literal('{"sub": "$user", "amr": [{"method": "otp"}]}')};\n',
    );
    return session;
  }

  void _write(String sql) => _process.stdin.add(utf8.encode(sql));

  /// An `Rpc`. Every parameter is a quoted literal that Postgres reads as the
  /// parameter's type, as it does what the API passes on.
  Future<Object?> call(String function, Map<String, Object?> params) async {
    final arguments = [
      for (final MapEntry(:key, :value) in params.entries)
        '${_name(key)} => ${switch (value) {
          null => 'null',
          String() => _literal(value),
          _ => _literal(jsonEncode(value)),
        }}',
    ];
    _write(
      'begin;\n'
      'select public.${_name(function)}(${arguments.join(', ')});\n'
      '\\echo :SQLSTATE\n'
      'commit;\n',
    );
    String? answer;
    while (await _lines.moveNext()) {
      final line = _lines.current;
      if (line.startsWith('{')) {
        answer = line;
        continue;
      }
      return switch (line) {
        '00000' => jsonDecode(answer!),
        // No right to run it, which over HTTP is a missing token.
        '42501' => throw const SyncSignedOut(),
        _ => throw const SyncServerFailure(),
      };
    }
    throw const SyncOffline();
  }

  Future<void> close() async {
    await _process.stdin.close();
    await _process.exitCode;
  }
}

/// Runs [sql] as whoever [database] names, and gives the first line.
Future<String> psqlAdmin(String psql, String database, String sql) async {
  final result = await Process.run(
    psql,
    ['-X', '-q', '-At', '-v', 'ON_ERROR_STOP=1', '-d', database, '-c', sql],
    stdoutEncoding: utf8,
    stderrEncoding: utf8,
  );
  if (result.exitCode != 0) throw StateError('psql: ${result.stderr}');
  return (result.stdout as String).trim();
}

/// [value] quoted. With Postgres' standard strings only the quote is special,
/// and psql reads nothing inside it.
String _literal(String value) => "'${value.replaceAll("'", "''")}'";

String _name(String name) {
  if (!RegExp(r'^[a-z_]+$').hasMatch(name)) throw ArgumentError(name);
  return name;
}
