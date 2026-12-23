/// Sign-in on Supabase.
library;

import 'dart:async';
import 'dart:convert';

import 'package:supabase/supabase.dart' hide AuthUser;

import 'session_store.dart';
import 'sync_auth.dart';
import 'sync_server.dart';

/// How long a code may take to be sent or checked.
const _timeout = Duration(seconds: 20);

/// A token is renewed this many seconds before its end. The library does it by
/// itself from 30 seconds on, inside a request, which must not happen.
const _margin = 60;

/// The refusals of a renewal after which only signing in again helps. Any
/// other, such as a wrong key in the build, must not cost the user the session.
const _over = {
  'refresh_token_not_found',
  'refresh_token_already_used',
  'session_not_found',
  'session_expired',
  'user_not_found',
  'user_banned',
};

/// [SyncAuth] for the client that carries the requests.
///
/// The client must neither renew by timer nor use PKCE, which is for links:
/// `AuthClientOptions(autoRefreshToken: false, authFlowType: implicit)`.
///
/// The tabs of a browser share one session and one [SessionStore]. A session
/// is renewed with a token that works once, so the tab that comes second must
/// take what the first one stored instead of signing everybody out.
class SupabaseAuth implements SyncAuth {
  SupabaseAuth(this._client, this._store) {
    _events = _client.auth.onAuthStateChange.listen(_heard, onError: (_) {});
  }

  final SupabaseClient _client;
  final SessionStore _store;
  late final StreamSubscription<AuthState> _events;
  final _changes = StreamController<AuthUser?>.broadcast();

  /// The session in use. A new object with every change, so that whoever
  /// waited can tell whether it is still the same.
  _Kept? _kept;

  /// The renewal under way, shared by all who wait for one.
  Future<void>? _freshening;

  /// The last write to the store. They go one after the other: a slow write
  /// must not bring back what was cleared after it.
  Future<void> _written = Future.value();

  var _signOuts = 0;

  @override
  AuthUser? get user => _kept?.user;

  @override
  Stream<AuthUser?> watch() => Stream.multi((listener) {
    listener.add(user);
    final changes = _changes.stream.listen(
      listener.add,
      onDone: listener.close,
    );
    listener.onCancel = changes.cancel;
  });

  @override
  Future<void> restore() async {
    final stored = await _read();
    if (_kept == null && stored != null) _take(stored);
  }

  @override
  Future<void> sendCode(String email) async {
    try {
      await _client.auth
          .signInWithOtp(email: _plain(email), shouldCreateUser: true)
          .timeout(_timeout);
    } catch (e) {
      throw _problem(e, verifying: false);
    }
  }

  @override
  Future<AuthUser> verify(String email, String code) async {
    final signOuts = _signOuts;
    final _Kept kept;
    try {
      final answer = _client.auth.verifyOTP(
        email: _plain(email),
        // Pasted from a mail it can come as "482 915".
        token: code.replaceAll(RegExp(r'\s'), ''),
        type: OtpType.email,
      );
      final response = await answer.timeout(
        _timeout,
        onTimeout: () {
          // An answer after this must not sign in behind the user's back.
          answer.then((_) => _show()).ignore();
          throw TimeoutException(null);
        },
      );
      kept = _Kept.issued(response.session!);
    } catch (e) {
      throw _problem(e, verifying: true);
    }
    if (_signOuts != signOuts) {
      _show();
      throw const AuthFailed();
    }
    _take(kept);
    await _write(kept);
    return kept.user;
  }

  @override
  Future<void> signOut() {
    _signOuts++;
    return _end();
  }

  /// Makes sure that the next request goes out with a good token. Throws a
  /// [SyncException] when it cannot.
  Future<void> freshen() =>
      _freshening ??= _freshen().whenComplete(() => _freshening = null);

  Future<void> _freshen() async {
    // One turn or two are the rule. The end is there so that nothing the
    // server or another tab does can make this ask for ever.
    for (var turn = 0; turn < 8; turn++) {
      final mine = _kept;
      if (mine == null) throw const SyncSignedOut();
      if (_client.auth.currentSession == null) {
        await _settle();
        continue;
      }
      if (mine.isGood) return;

      final stored = await _read();
      if (!identical(_kept, mine)) continue;
      if (stored != null &&
          stored.replaces(mine) &&
          !mine.isNewerThan(stored)) {
        _take(stored);
        continue;
      }

      final (renewed, problem) = await _renew(mine);
      if (!identical(_kept, mine)) continue;
      if (renewed != null) {
        _take(renewed);
        await _write(renewed);
        if (identical(_kept, renewed)) return;
        continue;
      }
      // Another tab may have been faster since.
      final other = await _read();
      if (!identical(_kept, mine)) continue;
      if (other != null && other.replaces(mine)) {
        _take(other);
        continue;
      }
      if (problem is SyncSignedOut) await _end();
      throw problem!;
    }
    throw const SyncOffline();
  }

  /// The session that follows [mine], or why there is none. Changes nothing.
  Future<(_Kept?, SyncException?)> _renew(_Kept mine) async {
    final token = mine.session.refreshToken;
    if (token == null) return (null, const SyncSignedOut());
    try {
      final answer = _client.auth.refreshSession(token);
      // By itself the library signs out when it is refused, in all tabs, even
      // those that hold a newer session. It leaves that to whoever sets a
      // session while the request is under way.
      _show();
      final session = (await answer).session;
      if (session == null) return (null, const SyncServerFailure());
      // Refused as already used, it answers with the one it has.
      return session.accessToken == mine.session.accessToken
          ? (null, const SyncSignedOut())
          : (_Kept.issued(session), null);
    } on AuthException catch (e) {
      return (
        null,
        switch (e) {
          AuthRetryableFetchException() => const SyncOffline(),
          _ when _over.contains(e.code) => const SyncSignedOut(),
          // 409: another renewal of this session is under way.
          _ when const {'408', '409', '429'}.contains(e.statusCode) =>
            const SyncOffline(),
          _ => const SyncServerFailure(),
        },
      );
    } catch (_) {
      return (null, const SyncServerFailure());
    }
  }

  /// The library changed its session: another tab told it to, or it renewed
  /// inside a request after all.
  void _heard(AuthState state) {
    final session = _client.auth.currentSession;
    if (session == null) {
      if (_kept != null) unawaited(_settle());
      return;
    }
    if (session.refreshToken == _kept?.session.refreshToken) return;
    // Anything else [verify] sees to.
    if (!state.fromBroadcast && state.event != AuthChangeEvent.tokenRefreshed) {
      return;
    }
    final kept = _Kept.issued(session);
    _take(kept);
    if (!state.fromBroadcast) unawaited(_write(kept));
  }

  /// The library lost its session. Whether it is really over, the store knows:
  /// signing out empties it first.
  Future<void> _settle() async {
    final mine = _kept;
    final stored = await _read();
    if (identical(_kept, mine)) _take(stored);
  }

  Future<void> _end() async {
    _set(null);
    await _write(null);
    // The other tabs hear of this, and then look into the store.
    if (_kept == null) _show();
  }

  void _take(_Kept? kept) {
    _set(kept);
    _show();
  }

  void _set(_Kept? kept) {
    final before = user;
    _kept = kept;
    if (user != before && !_changes.isClosed) _changes.add(user);
  }

  /// Gives the library the session in use.
  void _show() {
    final auth = _client.auth;
    if (_kept case final kept?) {
      auth.setInitialSession(kept.text).ignore();
      auth.currentSession?.expiresAt = kept.until;
    } else if (auth.currentSession != null) {
      // Here at once; the server hears of it if it can be reached.
      auth.signOut().ignore();
    }
  }

  Future<_Kept?> _read() async {
    try {
      return _Kept.of(await _store.read());
    } catch (_) {
      return null;
    }
  }

  /// Without a store that works, the session lasts as long as the app runs.
  Future<void> _write(_Kept? kept) => _written = _written.then((_) async {
    try {
      await (kept == null ? _store.clear() : _store.write(kept.text));
    } catch (_) {}
  });

  Future<void> dispose() async {
    await _events.cancel();
    await _changes.close();
  }
}

int _now() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

/// A session, and until when its token is good in seconds by this device's
/// clock. The token itself only says it by the server's, and one of the two
/// can be hours off.
class _Kept {
  _Kept(this.session, this.until);

  /// One that came just now.
  _Kept.issued(Session session)
    : this(session, _now() + (session.expiresIn ?? 0));

  /// The one kept as [text], or null when that is none.
  static _Kept? of(String? text) {
    if (text == null) return null;
    try {
      final json = jsonDecode(text) as Map<String, Object?>;
      final session = Session.fromJson(json);
      return session == null
          ? null
          : _Kept(session, json['expires_at']! as int);
    } catch (_) {
      return null;
    }
  }

  final Session session;
  final int until;

  late final String text = jsonEncode({
    ...session.toJson(),
    'expires_at': until,
  });

  AuthUser get user =>
      AuthUser(id: session.user.id, email: session.user.email ?? '');

  /// With more time left than it ever had, the clock was set since.
  bool get isGood {
    final left = until - _now();
    return left > _margin && left <= (session.expiresIn ?? 0);
  }

  /// Whether this is another session of the user of [other].
  bool replaces(_Kept other) =>
      session.user.id == other.session.user.id &&
      session.refreshToken != other.session.refreshToken;

  /// By the server's clock.
  bool isNewerThan(_Kept other) =>
      (session.expiresAt ?? 0) > (other.session.expiresAt ?? 0);
}

String _plain(String email) => email.trim().toLowerCase();

AuthProblem _problem(Object error, {required bool verifying}) =>
    switch (error) {
      TimeoutException() => const AuthOffline(),
      AuthRetryableFetchException(statusCode: null) => const AuthOffline(),
      AuthException(statusCode: '429') => const AuthTooMany(),
      AuthException(code: 'otp_expired') => const AuthWrongCode(),
      // The address was good enough for the code to be sent.
      AuthException(statusCode: '403') ||
      AuthException(
        code: 'validation_failed',
      ) when verifying => const AuthWrongCode(),
      AuthException(code: 'email_address_invalid' || 'validation_failed') =>
        const AuthBadEmail(),
      AuthException(code: 'signup_disabled' || 'otp_disabled') =>
        const AuthClosed(),
      _ => const AuthFailed(),
    };
