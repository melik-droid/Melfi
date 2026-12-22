import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:melfi/data/sync/rpc_server.dart';
import 'package:melfi/data/sync/supabase_server.dart';
import 'package:melfi/data/sync/sync_server.dart';
import 'package:supabase/supabase.dart';

const _secret = 'kira parası', _user = 'a';
final _now = DateTime.utc(2026, 3, 1, 12);

OutgoingRecord _record(String id, [Map<String, Object?>? data]) =>
    OutgoingRecord(
      kind: 'movements',
      id: id,
      data: data ?? {'id': id, 'note': _secret},
      changedAt: 1000,
      version: 7,
      baseNo: 3,
    );

http.Response _json(Object? body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// A server whose every request goes to [handle].
SyncServer _server(Future<http.Response> Function(http.Request) handle) {
  final client = SupabaseClient(
    'http://server.test',
    'key',
    httpClient: MockClient((request) async {
      final response = await handle(request);
      return http.Response.bytes(
        response.bodyBytes,
        response.statusCode,
        headers: response.headers,
        request: request,
      );
    }),
  );
  addTearDown(client.dispose);
  client.auth.setInitialSession(
    jsonEncode({
      'access_token': 'token',
      'token_type': 'bearer',
      'user': {'id': _user, 'aud': '', 'created_at': ''},
    }),
  );
  return SupabaseSyncServer(client, userId: () => _user, freshen: () async {});
}

/// Every call the interface has.
Map<String, Future<Object?> Function(SyncServer)> _calls() => {
  'push': (s) => s.push(
    epoch: 1,
    device: 'phone',
    schema: 4,
    now: _now,
    records: [_record('1')],
  ),
  'pull': (s) => s.pull(schema: 4, after: 0),
  'startReplacement': (s) => s.startReplacement(epoch: 1, lastNo: 2, schema: 4),
  'addToReplacement': (s) => s.addToReplacement(
    replacement: 2,
    device: 'phone',
    now: _now,
    firstNo: 1,
    records: [_record('1')],
  ),
  'commitReplacement': (s) => s.commitReplacement(replacement: 2, count: 1),
  'overwritten': (s) => s.overwritten(),
  'deleteAccount': (s) => s.deleteAccount(),
};

/// Every call fails with [matcher], and says nothing about what was sent.
Future<void> _expectAll(SyncServer server, Matcher matcher) async {
  for (final MapEntry(:key, :value) in _calls().entries) {
    await expectLater(
      value(server),
      throwsA(
        allOf(
          matcher,
          predicate((e) => !'$e'.contains(_secret) && !'$e'.contains('key')),
        ),
      ),
      reason: key,
    );
  }
}

void main() {
  group('over HTTP', () {
    test('a call posts its parameters to its function', () async {
      final requests = <(String, Object?)>[];
      final server = _server((request) async {
        requests.add((request.url.path, jsonDecode(request.body)));
        return _json({
          'results': [
            {'outcome': 'accepted', 'no': 4},
          ],
        });
      });
      await _calls()['push']!(server);
      final (path, body) = requests.single;
      expect(path, '/rest/v1/rpc/sync_push');
      expect(body, {
        'p_epoch': 1,
        'p_device': 'phone',
        'p_schema': 4,
        'p_now': _now.millisecondsSinceEpoch,
        'p_records': [
          {
            'kind': 'movements',
            'id': '1',
            'data': {'id': '1', 'note': _secret},
            'changedAt': 1000,
            'version': 7,
            'baseNo': 3,
          },
        ],
      });
    });

    for (final (error, matcher) in [
      ('signed_out', isA<SyncSignedOut>()),
      ('update', isA<SyncUpdateRequired>()),
      ('epoch', isA<EpochChanged>()),
      ('changed', isA<AccountChanged>()),
      ('full', isA<SyncAccountFull>()),
      ('incomplete', isA<SyncServerFailure>()),
      ('something new', isA<SyncServerFailure>()),
    ]) {
      test('the answer $error', () async {
        await _expectAll(
          _server((_) async => _json({'error': error})),
          matcher,
        );
      });
    }

    /// PostgREST's error body, or what a gateway answers.
    for (final (name, status, body, matcher) in [
      ('no token', 401, {'code': '42501'}, isA<SyncSignedOut>()),
      ('no right', 403, {'code': '42501'}, isA<SyncSignedOut>()),
      ('a bad token', 401, {'code': 'PGRST301'}, isA<SyncSignedOut>()),
      ('an old token', 401, {'code': 'PGRST303'}, isA<SyncSignedOut>()),
      ('a plain 401', 401, {'message': 'no'}, isA<SyncSignedOut>()),
      ('408', 408, {'message': 'no'}, isA<SyncOffline>()),
      ('429', 429, {'message': 'no'}, isA<SyncOffline>()),
      ('502', 502, '<html>', isA<SyncOffline>()),
      ('503', 503, {'message': 'no'}, isA<SyncOffline>()),
      ('504', 504, '<html>', isA<SyncOffline>()),
      ('no database', 503, {'code': 'PGRST001'}, isA<SyncOffline>()),
      ('a busy pool', 504, {'code': 'PGRST003'}, isA<SyncOffline>()),
      ('too many connections', 503, {'code': '53300'}, isA<SyncOffline>()),
      ('a lost connection', 503, {'code': '08006'}, isA<SyncOffline>()),
      ('500', 500, {'message': 'no'}, isA<SyncServerFailure>()),
      ('a refused call', 400, {'code': '22023'}, isA<SyncServerFailure>()),
      ('no function', 404, {'code': 'PGRST202'}, isA<SyncServerFailure>()),
      ('a page', 200, '<html>', isA<SyncServerFailure>()),
      ('another shape', 200, <Object?>[], isA<SyncServerFailure>()),
      ('an empty object', 200, <String, Object?>{}, isA<SyncServerFailure>()),
    ]) {
      test(name, () async {
        // The server's words can quote the record that was sent.
        final response = body is Map && body.isNotEmpty
            ? _json({'message': _secret, 'details': _secret, ...body}, status)
            : body is String
            ? http.Response(body, status)
            : _json(body, status);
        await _expectAll(_server((_) async => response), matcher);
      });
    }

    test('a socket error', () async {
      await _expectAll(
        _server((_) => throw const SocketException('unreachable')),
        isA<SyncOffline>(),
      );
    });

    test('a failed client', () async {
      await _expectAll(
        _server((_) => throw http.ClientException('gone')),
        isA<SyncOffline>(),
      );
    });

    test('a broken TLS handshake', () async {
      await _expectAll(
        _server((_) => throw const HandshakeException('no')),
        isA<SyncOffline>(),
      );
    });
  });

  testWidgets('a call that takes 20 seconds is given up', (tester) async {
    final server = RpcSyncServer(
      (_, _, _) => Completer<Object?>().future,
      userId: () => _user,
    );
    Object? error;
    unawaited(
      server
          .pull(schema: 4, after: 0)
          .then<void>(
            (_) {},
            onError: (Object e) {
              error = e;
            },
          ),
    );
    await tester.pump(const Duration(seconds: 19));
    expect(error, isNull);
    await tester.pump(const Duration(seconds: 2));
    expect(error, isA<SyncOffline>());
  });

  group('over any transport', () {
    final sent = <(String, Map<String, Object?>)>[];
    setUp(sent.clear);

    RpcSyncServer answering(
      Object? Function(Map<String, Object?> params) answer,
    ) => RpcSyncServer((_, function, params) async {
      sent.add((function, params));
      return answer(params);
    }, userId: () => _user);

    test('answers become models', () async {
      final record = {
        'kind': 'movements',
        'id': '1',
        'data': {'note': 'a'},
        'changedAt': 5,
        'no': 2,
      };
      final page = await answering(
        (_) => {
          'epoch': 3,
          'records': [record],
          'cursor': 2,
          'more': true,
          'total': 7,
        },
      ).pull(schema: 4, after: 0);
      expect((page.epoch, page.cursor, page.more, page.total), (3, 2, true, 7));
      final one = page.records.single;
      expect(
        (one.kind, one.id, one.changedAt, one.no),
        ('movements', '1', 5, 2),
      );
      expect(one.data, {'note': 'a'});

      final results =
          await answering(
            (_) => {
              'results': [
                {'outcome': 'lost', 'no': 2, 'current': record},
                {'outcome': 'tooLarge', 'no': null},
              ],
            },
          ).push(
            epoch: 3,
            device: 'phone',
            schema: 4,
            now: _now,
            records: [_record('1'), _record('2')],
          );
      expect(
        [for (final r in results) (r.outcome, r.no, r.current?.no)],
        [(PushOutcome.lost, null, 2), (PushOutcome.tooLarge, null, null)],
      );

      final lost = (await answering(
        (_) => {
          'versions': [
            {
              'id': 'v',
              'kind': 'movements',
              'recordId': '1',
              'data': {'note': 'a'},
              'winner': {'note': 'b'},
              'lostAt': 7,
            },
          ],
        },
      ).overwritten()).single;
      expect((lost.id, lost.kind, lost.recordId), ('v', 'movements', '1'));
      expect(lost.data, {'note': 'a'});
      expect(lost.winner, {'note': 'b'});
      expect(lost.lostAt, DateTime.fromMillisecondsSinceEpoch(7));

      final number = await answering((_) => {'replacement': 9})
          .startReplacement(epoch: 3, lastNo: 2, schema: 4);
      expect(number, 9);
    });

    test('characters Postgres cannot hold are left out', () async {
      final zero = String.fromCharCode(0);
      final high = String.fromCharCode(0xD800);
      final low = String.fromCharCode(0xDC00);
      final data = <String, Object?>{
        'a${zero}b': '$low x$zero 😀 ğ $high',
        'movements': [
          {
            'note': '${high}y',
            'list': ['$zero$zero'],
            'amount': 5,
            'n': null,
          },
        ],
      };
      final server = answering(
        (params) => params.containsKey('p_first_no')
            ? {'ok': true}
            : {
                'results': [
                  {'outcome': 'accepted', 'no': 1},
                ],
              },
      );
      await server.push(
        epoch: 1,
        device: 'phone',
        schema: 4,
        now: _now,
        records: [_record('1', data)],
      );
      await server.addToReplacement(
        replacement: 2,
        device: 'phone',
        now: _now,
        firstNo: 1,
        records: [_record('1', data)],
      );
      for (final (_, params) in sent) {
        expect(
          (params['p_records']! as List).single,
          containsPair('data', {
            'ab': ' x 😀 ğ ',
            'movements': [
              {
                'note': 'y',
                'list': [''],
                'amount': 5,
                'n': null,
              },
            ],
          }),
        );
      }
      // The caller's record is as it was.
      expect(data.keys.first, 'a${zero}b');
    });

    test('more records than a call takes go in several', () async {
      final records = [for (var i = 0; i < 450; i++) _record('$i')];
      var no = 0;
      final server = answering(
        (params) => params.containsKey('p_first_no')
            ? {'ok': true}
            : {
                'results': [
                  for (final _ in params['p_records']! as List)
                    {'outcome': 'accepted', 'no': ++no},
                ],
              },
      );
      final results = await server.push(
        epoch: 1,
        device: 'phone',
        schema: 4,
        now: _now,
        records: records,
      );
      expect(
        [for (final r in results) r.no],
        [for (var i = 1; i <= 450; i++) i],
      );
      await server.addToReplacement(
        replacement: 2,
        device: 'phone',
        now: _now,
        firstNo: 11,
        records: records,
      );
      expect(
        [
          for (final (_, p) in sent)
            (p['p_first_no'], (p['p_records']! as List).length),
        ],
        [
          (null, 200),
          (null, 200),
          (null, 50),
          (11, 200),
          (211, 200),
          (411, 50),
        ],
      );
    });

    test('all parts of a call go to the account it began with', () async {
      final users = <String>[];
      var user = 'a';
      final server = RpcSyncServer((caller, _, params) async {
        users.add(caller);
        // Another tab signs in.
        user = 'b';
        return {
          'ok': true,
          'results': [
            for (final _ in params['p_records']! as List)
              {'outcome': 'accepted', 'no': 1},
          ],
        };
      }, userId: () => user);
      final records = [for (var i = 0; i < 450; i++) _record('$i')];

      await server.push(
        epoch: 1,
        device: 'phone',
        schema: 4,
        now: _now,
        records: records,
      );
      expect(users, ['a', 'a', 'a']);

      users.clear();
      user = 'a';
      await server.addToReplacement(
        replacement: 2,
        device: 'phone',
        now: _now,
        firstNo: 1,
        records: records,
      );
      expect(users, ['a', 'a', 'a']);
    });

    test('without a session nothing is sent', () async {
      var asked = 0;
      final server = RpcSyncServer((_, _, _) async {
        asked++;
        return null;
      }, userId: () => null);
      await _expectAll(server, isA<SyncSignedOut>());
      expect(asked, 0);
    });

    test('no records are one call still', () async {
      // It is what tells a changed account.
      await expectLater(
        answering((_) => {'error': 'epoch'}).push(
          epoch: 1,
          device: 'phone',
          schema: 4,
          now: _now,
          records: const [],
        ),
        throwsA(isA<EpochChanged>()),
      );
      expect(sent, hasLength(1));
    });

    test('a page is never asked for larger than the server gives', () async {
      await answering(
        (_) => {'epoch': 0, 'records': <Object?>[], 'cursor': 0, 'more': false},
      ).pull(schema: 4, after: 0, limit: 100000);
      expect(sent.single.$2['p_limit'], 500);
    });

    test('anything else that goes wrong is a server failure', () async {
      final server = RpcSyncServer(
        (_, _, _) => throw StateError(_secret),
        userId: () => _user,
      );
      await _expectAll(server, isA<SyncServerFailure>());
    });
  });
}
