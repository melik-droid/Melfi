/// The server as a set of functions to call, however a call gets there.
library;

import 'dart:async';
import 'dart:math';

import 'sync_server.dart';

/// Runs one function of the server with its parameters and gives its answer,
/// decoded from JSON. Throws a [SyncException] when there is none, and
/// [SyncSignedOut] rather than run it for anyone but [user].
typedef Rpc = Future<Object?> Function(
  String user,
  String function,
  Map<String, Object?> params,
);

const _timeout = Duration(seconds: 20);

/// The most records the functions take in one call, and give in one page.
const _perCall = 200, _perPage = 500;

/// [SyncServer] over the functions of `supabase/migrations`.
///
/// What goes wrong leaves here as a [SyncException] and nothing else: the
/// original error may hold a record.
class RpcSyncServer implements SyncServer {
  RpcSyncServer(this._rpc, {required this._userId});

  final Rpc _rpc;
  final String? Function() _userId;

  @override
  String? get userId => _userId();

  Future<T> _call<T>(
    String? user,
    String function,
    Map<String, Object?> params,
    T Function(Map<String, Object?> answer) read,
  ) async {
    if (user == null) throw const SyncSignedOut();
    try {
      final answer = await _rpc(
        user,
        function,
        params,
      ).timeout(_timeout) as Map<String, Object?>;
      if (answer['error'] case final String error) throw _refusal(error);
      return read(answer);
    } on SyncException {
      rethrow;
    } on TimeoutException {
      throw const SyncOffline();
    } catch (_) {
      throw const SyncServerFailure();
    }
  }

  @override
  Future<List<PushResult>> push({
    required int epoch,
    required String device,
    required int schema,
    required DateTime now,
    required List<OutgoingRecord> records,
  }) async {
    // Asked once: every part has to go to the same account.
    final user = userId;
    return [
      for (final (_, part) in _parts(records))
        ...await _call(
          user,
          'sync_push',
          {
            'p_epoch': epoch,
            'p_device': device,
            'p_schema': schema,
            'p_now': now.millisecondsSinceEpoch,
            'p_records': part,
          },
          (answer) {
            final results = answer['results']! as List;
            if (results.length != part.length) throw const SyncServerFailure();
            return [for (final result in results) _result(result)];
          },
        ),
    ];
  }

  @override
  Future<PullPage> pull({
    required int schema,
    required int after,
    int limit = _perPage,
  }) => _call(
    userId,
    'sync_pull',
    {'p_schema': schema, 'p_after': after, 'p_limit': min(limit, _perPage)},
    (answer) => PullPage(
      epoch: answer['epoch']! as int,
      records: [
        for (final record in answer['records']! as List) _record(record),
      ],
      cursor: answer['cursor']! as int,
      more: answer['more']! as bool,
      total: answer['total'] as int?,
    ),
  );

  @override
  Future<int> startReplacement({
    required int epoch,
    required int lastNo,
    required int schema,
  }) => _call(userId, 'sync_replace_start', {
    'p_epoch': epoch,
    'p_last_no': lastNo,
    'p_schema': schema,
  }, (answer) => answer['replacement']! as int);

  @override
  Future<void> addToReplacement({
    required int replacement,
    required String device,
    required DateTime now,
    required int firstNo,
    required List<OutgoingRecord> records,
  }) async {
    final user = userId;
    for (final (start, part) in _parts(records)) {
      await _call(user, 'sync_replace_add', {
        'p_replacement': replacement,
        'p_device': device,
        'p_now': now.millisecondsSinceEpoch,
        'p_first_no': firstNo + start,
        'p_records': part,
      }, _done);
    }
  }

  @override
  Future<void> commitReplacement({
    required int replacement,
    required int count,
  }) => _call(userId, 'sync_replace_commit', {
    'p_replacement': replacement,
    'p_count': count,
  }, _done);

  @override
  Future<List<OverwrittenVersion>> overwritten() => _call(
    userId,
    'sync_overwritten_list',
    const {},
    (answer) => [
      for (final version in answer['versions']! as List) _version(version),
    ],
  );

  @override
  Future<void> deleteAccount() =>
      _call(userId, 'sync_delete_account', const {}, _done);
}

/// [records] as the server takes them, in parts no larger than a call may be,
/// each with where it starts. Without records there is still one part: the call
/// is what tells how the account stands.
Iterable<(int, List<Object?>)> _parts(List<OutgoingRecord> records) sync* {
  var start = 0;
  do {
    yield (
      start,
      [
        for (final record in records.skip(start).take(_perCall))
          {
            'kind': record.kind,
            'id': record.id,
            'data': _storable(record.data),
            'changedAt': record.changedAt,
            'version': record.version,
            'baseNo': record.baseNo,
          },
      ],
    );
    start += _perCall;
  } while (start < records.length);
}

/// [value] without U+0000 and lone surrogates in any of its strings. Postgres
/// refuses them, so one such note would hold back its whole call for good.
Object? _storable(Object? value) => switch (value) {
  // A pair of surrogates is one rune above these; only a lone one is inside.
  String() => String.fromCharCodes(
    value.runes.where((rune) => rune != 0 && (rune < 0xD800 || rune > 0xDFFF)),
  ),
  Map() => {
    for (final MapEntry(:key, :value) in value.entries)
      _storable(key)! as String: _storable(value),
  },
  List() => [for (final item in value) _storable(item)],
  _ => value,
};

SyncException _refusal(String error) => switch (error) {
  'signed_out' => const SyncSignedOut(),
  'update' => const SyncUpdateRequired(),
  'epoch' => const EpochChanged(),
  'changed' => const AccountChanged(),
  'full' => const SyncAccountFull(),
  _ => const SyncServerFailure(),
};

void _done(Map<String, Object?> answer) {
  if (answer['ok'] != true) throw const SyncServerFailure();
}

ServerRecord _record(Object? json) {
  final record = json! as Map<String, Object?>;
  return ServerRecord(
    kind: record['kind']! as String,
    id: record['id']! as String,
    data: record['data']! as Map<String, Object?>,
    changedAt: record['changedAt']! as int,
    no: record['no']! as int,
  );
}

PushResult _result(Object? json) {
  final result = json! as Map<String, Object?>;
  final outcome = PushOutcome.values.byName(result['outcome']! as String);
  return PushResult(
    outcome: outcome,
    no: outcome == PushOutcome.accepted ? result['no']! as int : null,
    current: outcome == PushOutcome.lost ? _record(result['current']) : null,
  );
}

OverwrittenVersion _version(Object? json) {
  final version = json! as Map<String, Object?>;
  return OverwrittenVersion(
    id: version['id']! as String,
    kind: version['kind']! as String,
    recordId: version['recordId']! as String,
    data: version['data']! as Map<String, Object?>,
    winner: version['winner']! as Map<String, Object?>,
    lostAt: DateTime.fromMillisecondsSinceEpoch(version['lostAt']! as int),
  );
}
