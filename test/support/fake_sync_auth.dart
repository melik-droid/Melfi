import 'dart:async';

import 'package:melfi/data/sync/sync_auth.dart';

/// Sign-in, in memory, for tests of what uses it.
class FakeSyncAuth implements SyncAuth {
  /// [kept] is who [restore] finds signed in.
  FakeSyncAuth({this.kept, this.code = '482915'});

  AuthUser? kept;

  /// The one code that is right, for every address a code was sent to.
  String code;

  /// While on, no call reaches the server.
  bool offline = false;

  /// Run before every call, with its name. It may wait, or throw an
  /// [AuthProblem].
  Future<void> Function(String call)? before;

  /// The addresses codes were sent to, in order.
  final sent = <String>[];

  final _changes = StreamController<AuthUser?>.broadcast();
  AuthUser? _user;

  /// The id of the account of [email].
  static String idOf(String email) => 'user:$email';

  @override
  AuthUser? get user => _user;

  @override
  Stream<AuthUser?> watch() => Stream.multi((listener) {
    listener.add(_user);
    final changes = _changes.stream.listen(listener.add);
    listener.onCancel = changes.cancel;
  });

  @override
  Future<void> restore() async {
    await before?.call('restore');
    become(kept);
  }

  @override
  Future<void> sendCode(String email) async {
    await _reach('sendCode');
    sent.add(_plain(email));
  }

  @override
  Future<AuthUser> verify(String email, String code) async {
    await _reach('verify');
    if (!sent.contains(_plain(email)) || code != this.code) {
      throw const AuthWrongCode();
    }
    final user = AuthUser(id: idOf(_plain(email)), email: _plain(email));
    become(user);
    return user;
  }

  @override
  Future<void> signOut() async {
    await before?.call('signOut');
    become(null);
  }

  /// The session changes from elsewhere: it ended, or another tab signed in.
  void become(AuthUser? user) {
    kept = user;
    if (user == _user) return;
    _user = user;
    _changes.add(user);
  }

  Future<void> _reach(String call) async {
    await before?.call(call);
    if (offline) throw const AuthOffline();
  }
}

String _plain(String email) => email.trim().toLowerCase();
