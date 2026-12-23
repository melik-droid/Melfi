import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:melfi/data/sync/session_store.dart';
import 'package:melfi/data/sync/supabase_auth.dart';
import 'package:melfi/data/sync/supabase_client.dart';
import 'package:melfi/data/sync/supabase_server.dart';
import 'package:melfi/data/sync/sync_auth.dart';
import 'package:melfi/data/sync/sync_server.dart';
import 'package:supabase/supabase.dart' hide AuthUser;

import '../../support/fake_sync_auth.dart';

const _email = 'ayse@example.com', _code = '482915';

http.Response _json(Object? body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {
    'content-type': 'application/json; charset=utf-8',
    'x-supabase-api-version': '2024-01-01',
  },
);

http.Response _refusal(String code, [int status = 400]) =>
    _json({'code': code, 'message': '$_email $_code'}, status);

/// A session as the server hands it out, with [left] until it ends. [token] is
/// what renews it.
Map<String, Object?> _session(
  String token, {
  Duration left = const Duration(hours: 1),
  String user = 'a',
  String email = _email,
}) {
  final end = DateTime.now().add(left).millisecondsSinceEpoch ~/ 1000;
  String part(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  final access = [
    part({'alg': 'HS256', 'typ': 'JWT'}),
    part({'sub': user, 'exp': end, 'jti': token}),
    part('signature'),
  ].join('.');
  return {
    'access_token': access,
    'token_type': 'bearer',
    'expires_in': 3600,
    'expires_at': end,
    'refresh_token': token,
    'user': {
      'id': user,
      'aud': 'authenticated',
      'email': email,
      'app_metadata': {'provider': 'email'},
      'user_metadata': <String, Object?>{},
      'created_at': '2026-01-01T00:00:00Z',
    },
  };
}

const _over = Duration(hours: -5);

class _Store implements SessionStore {
  _Store([Map<String, Object?>? session])
    : text = session == null ? null : jsonEncode(session);

  String? text;

  /// While on, every call throws.
  bool broken = false;

  /// Waited for by every write.
  Future<void>? writing;

  /// What renews the session kept here.
  Object? get token => switch (text) {
    final text? => (jsonDecode(text) as Map)['refresh_token'],
    null => null,
  };

  void _check() {
    if (broken) throw StateError('no store');
  }

  @override
  Future<String?> read() async {
    _check();
    return text;
  }

  @override
  Future<void> write(String session) async {
    _check();
    await writing;
    text = session;
  }

  @override
  Future<void> clear() async {
    _check();
    text = null;
  }
}

/// A [SupabaseAuth] whose requests go to [answer].
class _Device {
  _Device(
    this.store, [
    http.Response Function(http.Request)? answer,
    http.Client Function(http.Client line)? through,
  ]) : answer = answer ?? ((_) => _json(const <String, Object?>{})) {
    final line = MockClient((request) async {
      requests.add(request);
      await waiting;
      final response = this.answer(request);
      return http.Response.bytes(
        response.bodyBytes,
        response.statusCode,
        headers: response.headers,
        request: request,
      );
    });
    client = newSupabaseClient(
      'http://server.test',
      'key',
      through?.call(line) ?? line,
    );
    client.auth.onAuthStateChange.listen(
      (state) => events.add(state.event),
      onError: (_) {},
    );
    auth = SupabaseAuth(client, store);
    addTearDown(() {
      // Not waited for: what began in a fake zone never ends outside of it.
      auth.dispose().ignore();
      client.dispose().ignore();
    });
  }

  final _Store store;
  http.Response Function(http.Request) answer;

  /// Waited for by every request.
  Future<void>? waiting;
  final requests = <http.Request>[];

  /// What the library told its listeners, and with that the other tabs.
  final events = <AuthChangeEvent>[];
  late final SupabaseClient client;
  late final SupabaseAuth auth;

  List<String> get paths => [for (final r in requests) r.url.path];
  Map<String, Object?> get body =>
      jsonDecode(requests.last.body) as Map<String, Object?>;

  /// Another tab signs in with [session].
  Future<void> signedInElsewhere(Map<String, Object?> session) async {
    await client.auth.setInitialSession(jsonEncode(session));
    // ignore: invalid_use_of_internal_member
    client.auth.notifyAllSubscribers(
      AuthChangeEvent.signedIn,
      broadcast: false,
    );
    await pumpEventQueue();
  }

  /// The session the library sends requests with.
  String? get inUse => client.auth.currentSession?.refreshToken;
}

/// One that starts with [session] kept.
Future<_Device> _started(
  Map<String, Object?> session, [
  http.Response Function(http.Request)? answer,
]) async {
  final device = _Device(_Store(session), answer);
  await device.auth.restore();
  return device;
}

Never _noNetwork(http.Request _) => throw const SocketException('unreachable');

/// Runs [body] to its end without waiting for the library's own pauses.
void _inNoTime(Future<void> Function() body) => fakeAsync((async) {
  Object? error;
  StackTrace? stack;
  var done = false;
  unawaited(
    body().then<void>(
      (_) => done = true,
      onError: (Object e, StackTrace s) {
        done = true;
        error = e;
        stack = s;
      },
    ),
  );
  async.elapse(const Duration(minutes: 5));
  expect(done, isTrue, reason: 'still waiting');
  if (error case final error?) Error.throwWithStackTrace(error, stack!);
});

/// Fails with [T], and names neither the address nor the code.
Matcher _fails<T>() => throwsA(
  allOf(
    isA<T>(),
    predicate((e) => !'$e'.contains(_email) && !'$e'.contains(_code)),
  ),
);

void main() {
  group('a code', () {
    test('is asked for with the plain address', () async {
      final device = _Device(_Store());
      await device.auth.sendCode('  Ayse@Example.com ');
      expect(device.paths, ['/auth/v1/otp']);
      expect(device.body, containsPair('email', _email));
      expect(device.body, containsPair('create_user', true));
      expect(device.auth.user, isNull);
    });

    test('signs in, and the session is kept', () async {
      final device = _Device(_Store(), (_) => _json(_session('one')));
      final user = await device.auth.verify(' Ayse@example.com', '482 915\n');
      expect(device.paths, ['/auth/v1/verify']);
      expect(device.body, containsPair('type', 'email'));
      expect(device.body, containsPair('email', _email));
      expect(device.body, containsPair('token', _code));
      expect((user.id, user.email), ('a', _email));
      expect(device.auth.user, user);
      expect(device.store.token, 'one');

      final again = _Device(device.store);
      await again.auth.restore();
      expect(again.auth.user, user);
    });

    test('signs in although nothing can be kept', () async {
      final device = _Device(
        _Store()..broken = true,
        (_) => _json(_session('one')),
      );
      await device.auth.verify(_email, _code);
      expect(device.auth.user?.id, 'a');
    });

    for (final (name, answer, matcher) in [
      ('expired', _refusal('otp_expired', 403), _fails<AuthWrongCode>()),
      ('expired, 400', _refusal('otp_expired'), _fails<AuthWrongCode>()),
      ('403', _refusal('something', 403), _fails<AuthWrongCode>()),
      (
        'no code at all',
        _refusal('validation_failed'),
        _fails<AuthWrongCode>(),
      ),
      ('429', _refusal('over_request_rate_limit', 429), _fails<AuthTooMany>()),
      ('500', _refusal('unexpected_failure', 500), _fails<AuthFailed>()),
      ('no session', _json(<String, Object?>{}), _fails<AuthFailed>()),
      ('another shape', _json([1]), _fails<AuthFailed>()),
    ]) {
      test('is refused: $name', () async {
        final device = _Device(_Store(), (_) => answer);
        await expectLater(device.auth.verify(_email, _code), matcher);
        expect(device.auth.user, isNull);
        expect(device.store.text, isNull);
      });
    }

    for (final (name, answer, matcher) in [
      (
        'a bad address',
        _refusal('email_address_invalid'),
        _fails<AuthBadEmail>(),
      ),
      ('no address', _refusal('validation_failed'), _fails<AuthBadEmail>()),
      (
        'too many',
        _refusal('over_email_send_rate_limit', 429),
        _fails<AuthTooMany>(),
      ),
      (
        'no new accounts',
        _refusal('signup_disabled', 422),
        _fails<AuthClosed>(),
      ),
      (
        'no new accounts by code',
        _refusal('otp_disabled', 422),
        _fails<AuthClosed>(),
      ),
      (
        '403',
        _refusal('email_address_not_authorized', 403),
        _fails<AuthFailed>(),
      ),
      ('500', _refusal('unexpected_failure', 500), _fails<AuthFailed>()),
    ]) {
      test('is not sent: $name', () async {
        final device = _Device(_Store(), (_) => answer);
        await expectLater(device.auth.sendCode(_email), matcher);
      });
    }

    test('without a connection', () async {
      final device = _Device(_Store(), _noNetwork);
      await expectLater(device.auth.sendCode(_email), _fails<AuthOffline>());
      await expectLater(
        device.auth.verify(_email, _code),
        _fails<AuthOffline>(),
      );
    });

    test('without an answer', () {
      _inNoTime(() async {
        final device = _Device(_Store(), (_) => _json(_session('one')));
        final answer = Completer<void>();
        device.waiting = answer.future;
        await expectLater(device.auth.sendCode(_email), _fails<AuthOffline>());
        await expectLater(
          device.auth.verify(_email, _code),
          _fails<AuthOffline>(),
        );
        // One that comes after all signs nobody in.
        answer.complete();
        await pumpEventQueue();
        expect(device.auth.user, isNull);
        expect(device.inUse, isNull);
        expect(device.store.text, isNull);
      });
    });

    test('accepted after signing out signs nobody in', () async {
      final device = _Device(_Store(), (_) => _json(_session('one')));
      final answer = Completer<void>();
      device.waiting = answer.future;
      final verified = expectLater(
        device.auth.verify(_email, _code),
        _fails<AuthFailed>(),
      );
      await device.auth.signOut();
      answer.complete();
      await verified;
      expect(device.auth.user, isNull);
      expect(device.inUse, isNull);
      expect(device.store.text, isNull);
    });
  });

  group('restore', () {
    test(
      'has the user without a request, also when the token ran out',
      () async {
        for (final left in [const Duration(hours: 1), _over]) {
          final device = await _started(_session('one', left: left));
          expect(
            (device.auth.user?.id, device.auth.user?.email),
            ('a', _email),
          );
          expect(device.requests, isEmpty);
        }
      },
    );

    for (final text in ['', 'rubbish', '[]', '{}', '{"access_token":"x"}']) {
      test('has nobody with "$text"', () async {
        final device = _Device(_Store()..text = text);
        await device.auth.restore();
        expect(device.auth.user, isNull);
      });
    }

    test('has nobody when the store fails', () async {
      final device = _Device(_Store(_session('one'))..broken = true);
      await device.auth.restore();
      expect(device.auth.user, isNull);
    });
  });

  test('watch tells who is signed in, now and later', () async {
    final device = _Device(_Store(), (_) => _json(_session('one')));
    final seen = <String?>[];
    final watching = device.auth.watch().listen((user) => seen.add(user?.id));
    await pumpEventQueue();
    await device.auth.verify(_email, _code);
    await pumpEventQueue();
    await device.auth.signOut();
    await pumpEventQueue();
    expect(seen, [null, 'a', null]);
    await watching.cancel();
  });

  group('signOut', () {
    test('ends this session on the server and here', () async {
      final device = await _started(_session('one'));
      await device.auth.signOut();
      await pumpEventQueue();
      expect(device.paths, ['/auth/v1/logout']);
      expect(device.requests.single.url.queryParameters, {'scope': 'local'});
      expect(device.auth.user, isNull);
      expect(device.inUse, isNull);
      expect(device.store.text, isNull);
    });

    test('is done without a connection', () async {
      final device = await _started(_session('one'), _noNetwork);
      await device.auth.signOut();
      expect(device.auth.user, isNull);
      expect(device.store.text, isNull);
      await expectLater(device.auth.freshen(), throwsA(isA<SyncSignedOut>()));
    });

    test('is done when the store fails', () async {
      final device = await _started(_session('one'));
      device.store.broken = true;
      await device.auth.signOut();
      expect(device.auth.user, isNull);
    });

    test('is not undone by a renewal on its way', () async {
      final device = await _started(
        _session('one', left: _over),
        (_) => _json(_session('two')),
      );
      final answer = Completer<void>();
      device.waiting = answer.future;
      final renewal = expectLater(
        device.auth.freshen(),
        throwsA(isA<SyncSignedOut>()),
      );
      await pumpEventQueue();
      await device.auth.signOut();
      answer.complete();
      await renewal;
      expect(device.auth.user, isNull);
      expect(device.inUse, isNull);
      expect(device.store.text, isNull);
    });

    test('is not undone by a slow write', () async {
      final device = _Device(_Store(), (_) => _json(_session('one')));
      final written = Completer<void>();
      device.store.writing = written.future;
      unawaited(device.auth.verify(_email, _code));
      await pumpEventQueue();
      final signedOut = device.auth.signOut();
      written.complete();
      await signedOut;
      expect(device.store.text, isNull);
    });
  });

  group('freshen', () {
    test('asks for nothing while the token is good', () async {
      final device = await _started(_session('one'));
      await device.auth.freshen();
      expect(device.requests, isEmpty);
    });

    test('without a session', () async {
      final device = _Device(_Store());
      await expectLater(device.auth.freshen(), throwsA(isA<SyncSignedOut>()));
      expect(device.requests, isEmpty);
    });

    test('a renewal that hangs does not hold up the next', () {
      fakeAsync((async) {
        final device = _Device(
          _Store(_session('one', left: _over)),
          (_) => _json(_session('two')),
          PatientClient.new,
        );
        device.waiting = Completer<void>().future;
        Object? error;
        unawaited(
          device.auth.restore().then(
            (_) => device.auth.freshen().then<void>(
              (_) {},
              onError: (Object e) => error = e,
            ),
          ),
        );
        // The library counts its own tries by the real clock, which stands
        // still here; outside it gives up after the first.
        async.elapse(const Duration(minutes: 5));
        expect(error, isA<SyncOffline>());
        expect(device.auth.user?.id, 'a');

        device.waiting = null;
        unawaited(device.auth.freshen());
        async.elapse(const Duration(seconds: 1));
        expect(device.inUse, 'two');
      });
    });

    test('renews once for two calls', () async {
      final device = await _started(
        _session('one', left: _over),
        (_) => _json(_session('two')),
      );
      await Future.wait([device.auth.freshen(), device.auth.freshen()]);
      expect(device.paths, ['/auth/v1/token']);
      expect(device.body, {'refresh_token': 'one'});
      expect(device.inUse, 'two');
      expect(device.store.token, 'two');
      await device.auth.freshen();
      expect(device.requests, hasLength(1));
    });

    test('renews once although the new token is short as well', () async {
      final device = await _started(
        _session('one', left: _over),
        (_) => _json({..._session('two'), 'expires_in': 5}),
      );
      await device.auth.freshen();
      expect(device.requests, hasLength(1));
      expect(device.store.token, 'two');
    });

    test('gives up when every session it takes is refused', () async {
      var others = 0;
      late final _Device device;
      device = await _started(_session('one', left: _over), (_) {
        device.store.text = jsonEncode(_session('other$others', left: _over));
        others++;
        return _refusal('refresh_token_already_used');
      });
      await expectLater(device.auth.freshen(), throwsA(isA<SyncOffline>()));
      expect(others, lessThan(10));
    });

    test('renews before the library would by itself', () async {
      // It does from 30 seconds on, inside the request.
      final device = await _started(
        _session('one', left: const Duration(seconds: 45)),
        (_) => _json(_session('two')),
      );
      await device.auth.freshen();
      expect(device.store.token, 'two');
    });

    test('takes what another tab renewed', () async {
      final device = await _started(_session('one', left: _over));
      device.store.text = jsonEncode(_session('two'));
      await device.auth.freshen();
      expect(device.requests, isEmpty);
      expect(device.inUse, 'two');
      expect(device.auth.user?.id, 'a');
    });

    test('renews with the token another tab left, not its own', () async {
      final device = await _started(
        _session('one', left: _over),
        (_) => _json(_session('three')),
      );
      device.store.text = jsonEncode(
        _session('two', left: const Duration(hours: -2)),
      );
      await device.auth.freshen();
      expect(device.body, {'refresh_token': 'two'});
      expect(device.store.token, 'three');
    });

    test('does not go back to an older session', () async {
      final device = await _started(
        _session('two', left: const Duration(hours: -2)),
        (_) => _json(_session('three')),
      );
      device.store.text = jsonEncode(_session('one', left: _over));
      await device.auth.freshen();
      expect(device.body, {'refresh_token': 'two'});
    });

    test('does not take the session of another user', () async {
      final device = await _started(
        _session('one', left: _over),
        (_) => _json(_session('two')),
      );
      device.store.text = jsonEncode(_session('b', user: 'b'));
      await device.auth.freshen();
      expect(device.body, {'refresh_token': 'one'});
      expect(device.auth.user?.id, 'a');
    });

    test('refused because another tab was faster', () async {
      late final _Device device;
      device = await _started(_session('one', left: _over), (_) {
        device.store.text = jsonEncode(_session('two'));
        return _refusal('refresh_token_already_used');
      });
      final seen = <String?>[];
      device.auth.watch().listen((user) => seen.add(user?.id));
      await device.auth.freshen();
      await pumpEventQueue();
      expect(device.paths, ['/auth/v1/token']);
      expect(device.inUse, 'two');
      expect(device.store.token, 'two');
      expect(seen, ['a']);
      // The library would have signed the other tabs out.
      expect(device.events, isNot(contains(AuthChangeEvent.signedOut)));
    });

    for (final code in [
      'refresh_token_not_found',
      'refresh_token_already_used',
      'session_not_found',
      'session_expired',
      'user_not_found',
      'user_banned',
    ]) {
      test('refused for good: $code', () async {
        final device = await _started(
          _session('one', left: _over),
          (_) => _refusal(code),
        );
        await expectLater(device.auth.freshen(), throwsA(isA<SyncSignedOut>()));
        expect(device.auth.user, isNull);
        expect(device.inUse, isNull);
        expect(device.store.text, isNull);
      });
    }

    test('refused with a little time left', () async {
      final device = await _started(
        _session('one', left: const Duration(seconds: 45)),
        (_) => _refusal('refresh_token_already_used'),
      );
      await expectLater(device.auth.freshen(), throwsA(isA<SyncSignedOut>()));
      expect(device.store.text, isNull);
    });

    for (final (name, answer, matcher) in [
      ('busy', _refusal('conflict', 409), isA<SyncOffline>()),
      (
        'too many',
        _refusal('over_request_rate_limit', 429),
        isA<SyncOffline>(),
      ),
      (
        'a wrong key',
        _json({'message': 'Invalid API key'}, 401),
        isA<SyncServerFailure>(),
      ),
      ('a page', http.Response('<html>', 403), isA<SyncServerFailure>()),
      ('no session', _json(<String, Object?>{}), isA<SyncServerFailure>()),
      ('another shape', _json([1]), isA<SyncServerFailure>()),
    ]) {
      test('not renewed, session kept: $name', () async {
        final device = await _started(
          _session('one', left: _over),
          (_) => answer,
        );
        await expectLater(device.auth.freshen(), throwsA(matcher));
        expect(device.auth.user?.id, 'a');
        expect(device.inUse, 'one');
        expect(device.store.token, 'one');
      });
    }

    for (final (name, answer) in [
      ('no connection', _noNetwork),
      ('503', (http.Request _) => _refusal('x', 503)),
    ]) {
      test('$name, session kept', () {
        _inNoTime(() async {
          final device = await _started(_session('one', left: _over), answer);
          await expectLater(device.auth.freshen(), throwsA(isA<SyncOffline>()));
          expect(device.auth.user?.id, 'a');
          expect(device.store.token, 'one');
          device.answer = (_) => _json(_session('two'));
          await device.auth.freshen();
          expect(device.store.token, 'two');
        });
      });
    }

    test('somebody else signed in while it waited', () async {
      final device = await _started(_session('one', left: _over));
      device.answer = (request) => request.url.path.endsWith('/verify')
          ? _json(_session('b', user: 'b'))
          : _refusal('refresh_token_not_found');
      final answer = Completer<void>();
      device.waiting = answer.future;
      final renewal = device.auth.freshen();
      await pumpEventQueue();
      device.waiting = null;
      await device.auth.verify(_email, _code);
      answer.complete();
      await renewal;
      expect(device.auth.user?.id, 'b');
      expect(device.inUse, 'b');
      expect(device.store.token, 'b');
    });

    // The token's end is by the server's clock.
    for (final (name, off) in [
      ('ahead', const Duration(hours: -3)),
      ('behind', const Duration(hours: 3)),
    ]) {
      test('a new token is good on a device whose clock is $name', () async {
        final device = await _started(
          _session('one', left: _over),
          (_) => _json(_session('two', left: const Duration(hours: 1) + off)),
        );
        await device.auth.freshen();
        final again = _Device(device.store);
        await again.auth.restore();
        for (final one in [device, again]) {
          await one.auth.freshen();
          expect(one.client.auth.currentSession!.isExpired, isFalse);
        }
        expect(device.requests, hasLength(1));
        expect(again.requests, isEmpty);
      });
    }

    test('a token good for longer than any is renewed', () async {
      // The clock was ahead when it came, and was set right since.
      final device = await _started(
        _session('one', left: const Duration(hours: 4)),
        (_) => _json(_session('two')),
      );
      await device.auth.freshen();
      expect(device.store.token, 'two');
    });
  });

  // On the web the library sets its own session to what another tab says.
  group('the library signs out by itself', () {
    test('the store holds a session', () async {
      final device = await _started(_session('one'));
      device.client.auth.signOut().ignore();
      await pumpEventQueue();
      expect(device.auth.user?.id, 'a');
      expect(device.inUse, 'one');
    });

    test('the store is empty', () async {
      final device = await _started(_session('one'));
      device.store.text = null;
      device.client.auth.signOut().ignore();
      await pumpEventQueue();
      expect(device.auth.user, isNull);
    });

    test('and a request follows at once', () async {
      final device = await _started(_session('one'));
      device.client.auth.signOut().ignore();
      await device.auth.freshen();
      expect(device.inUse, 'one');
    });
  });

  test('a session the library renewed by itself is kept', () async {
    final device = await _started(
      _session('one'),
      (_) => _json(_session('two')),
    );
    await device.client.auth.refreshSession();
    await pumpEventQueue();
    expect(device.store.token, 'two');
    await device.auth.freshen();
    expect(device.requests, hasLength(1));
  });

  test('another tab signs in', () async {
    final device = await _started(_session('one'));
    await device.signedInElsewhere(_session('b', user: 'b'));
    expect(device.auth.user?.id, 'b');
    // Writing is up to the other tab.
    expect(device.store.token, 'one');
  });

  group('a call to the server', () {
    test('goes out with a fresh token', () async {
      final device = await _started(
        _session('one', left: _over),
        (request) => request.url.path.endsWith('/token')
            ? _json(_session('two'))
            : _json({'versions': <Object?>[]}),
      );
      final server = SupabaseSyncServer(
        device.client,
        userId: () => device.auth.user?.id,
        freshen: device.auth.freshen,
      );
      await server.overwritten();
      await server.overwritten();
      expect(device.paths, [
        '/auth/v1/token',
        '/rest/v1/rpc/sync_overwritten_list',
        '/rest/v1/rpc/sync_overwritten_list',
      ]);
      expect(
        device.requests.last.headers['Authorization'],
        'Bearer ${device.client.auth.currentSession!.accessToken}',
      );
    });

    test('does not go out when the session is over', () async {
      final device = await _started(
        _session('one', left: _over),
        (_) => _refusal('refresh_token_not_found'),
      );
      final server = SupabaseSyncServer(
        device.client,
        userId: () => device.auth.user?.id,
        freshen: device.auth.freshen,
      );
      await expectLater(server.overwritten(), throwsA(isA<SyncSignedOut>()));
      expect(device.paths, isNot(contains(startsWith('/rest'))));
    });

    test('does not go out when another tab signs in before it', () async {
      final device = await _started(_session('one'));
      final server = SupabaseSyncServer(
        device.client,
        userId: () => device.auth.user?.id,
        freshen: () async {
          await device.auth.freshen();
          await device.signedInElsewhere(_session('b', user: 'b'));
        },
      );
      expect(server.userId, 'a');
      await expectLater(server.overwritten(), throwsA(isA<SyncSignedOut>()));
      expect(device.paths, isEmpty);
      expect(server.userId, 'b');
    });

    test('has the token of the account it is for, even if another tab signs in '
        'while it goes out', () async {
      final device = await _started(
        _session('one'),
        (_) => _json({'versions': <Object?>[]}),
      );
      final token = device.client.auth.currentSession!.accessToken;
      var asked = 0;
      final server = SupabaseSyncServer(
        device.client,
        userId: () {
          // Right after the last look before the request.
          if (++asked == 2) {
            device.signedInElsewhere(_session('b', user: 'b')).ignore();
            return 'a';
          }
          return device.auth.user?.id;
        },
        freshen: device.auth.freshen,
      );
      await server.overwritten();
      expect((asked, device.auth.user?.id), (2, 'b'));
      expect(device.requests.single.headers['Authorization'], 'Bearer $token');
    });

    test('waits for the library to have its session back', () async {
      final device = await _started(_session('one'));
      final server = SupabaseSyncServer(
        device.client,
        userId: () => device.auth.user?.id,
        freshen: () async => device.client.auth.signOut().ignore(),
      );
      // Not signed out: the account is still the one of this device.
      await expectLater(server.overwritten(), throwsA(isA<SyncOffline>()));
      expect(device.paths, isNot(contains(startsWith('/rest'))));
    });

    test('is no sign-out when only the library was refused', () async {
      // The token ran out on the way, and another tab has renewed it.
      final device = await _started(
        _session('one'),
        (_) => _refusal('refresh_token_already_used'),
      );
      final server = SupabaseSyncServer(
        device.client,
        userId: () => device.auth.user?.id,
        freshen: () async {
          await device.auth.freshen();
          if (device.requests.isNotEmpty) return;
          device.client.auth.currentSession!.expiresAt = 0;
          device.store.text = jsonEncode(_session('two'));
        },
      );
      await expectLater(server.overwritten(), throwsA(isA<SyncOffline>()));
      expect(device.auth.user?.id, 'a');
      expect(device.inUse, 'two');
      expect(device.store.token, 'two');
    });
  });

  group('SecureSessionStore', () {
    test('keeps, and forgets', () async {
      FlutterSecureStorage.setMockInitialValues({});
      const store = SecureSessionStore(), plugin = FlutterSecureStorage();
      expect(await store.read(), isNull);
      await store.write('session');
      expect(await plugin.readAll(), {'melfi_session': 'session'});
      expect(await store.read(), 'session');
      await store.clear();
      expect(await plugin.readAll(), isEmpty);
    });

    test('has nothing when it cannot be read', () async {
      expect(await SecureSessionStore(_Unreadable()).read(), isNull);
    });
  });

  test('the fake behaves like it', () async {
    final auth = FakeSyncAuth();
    final seen = <String?>[];
    auth.watch().listen((user) => seen.add(user?.email));
    await expectLater(auth.verify(_email, _code), _fails<AuthWrongCode>());
    await auth.sendCode(' Ayse@Example.com ');
    expect(auth.sent, [_email]);
    await expectLater(auth.verify(_email, '111111'), _fails<AuthWrongCode>());
    final user = await auth.verify(_email, auth.code);
    expect((auth.user, user.email), (user, _email));
    await pumpEventQueue();
    auth.offline = true;
    await expectLater(auth.sendCode(_email), _fails<AuthOffline>());
    await auth.signOut();
    await pumpEventQueue();
    expect(seen, [null, _email, null]);

    final kept = FakeSyncAuth(kept: user);
    expect(kept.user, isNull);
    await kept.restore();
    expect(kept.user, user);
  });
}

/// Throws whatever is asked of it.
class _Unreadable extends Fake implements FlutterSecureStorage {}
