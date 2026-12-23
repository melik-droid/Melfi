/// Who is signed in on this device, and how they get there.
library;

import 'package:flutter/foundation.dart';

/// Signing in with a code by e-mail. There is no password.
///
/// [sendCode] and [verify] throw an [AuthProblem] and nothing else.
abstract interface class SyncAuth {
  /// Null without a session. Known after [restore].
  AuthUser? get user;

  /// [user], now and whenever it changes, also from another tab.
  Stream<AuthUser?> watch();

  /// Reads the session kept on this device. Never throws.
  Future<void> restore();

  /// Sends a code to [email], and creates the account if there is none.
  Future<void> sendCode(String email);

  /// Signs in with the code that came to [email].
  Future<AuthUser> verify(String email, String code);

  /// Ends the session on this device only. Done even offline.
  Future<void> signOut();
}

@immutable
class AuthUser {
  const AuthUser({required this.id, required this.email});

  final String id, email;

  @override
  bool operator ==(Object other) =>
      other is AuthUser && other.id == id && other.email == email;

  @override
  int get hashCode => Object.hash(id, email);
}

/// Why signing in did not work. Carries nothing about the user, so it can be
/// logged.
sealed class AuthProblem implements Exception {
  const AuthProblem();
}

/// The server was not reached.
final class AuthOffline extends AuthProblem {
  const AuthOffline();

  @override
  String toString() => 'AuthOffline';
}

/// The address is none.
final class AuthBadEmail extends AuthProblem {
  const AuthBadEmail();

  @override
  String toString() => 'AuthBadEmail';
}

/// The code is wrong or has expired; the server does not say which.
final class AuthWrongCode extends AuthProblem {
  const AuthWrongCode();

  @override
  String toString() => 'AuthWrongCode';
}

/// Asked too often. Waiting helps.
final class AuthTooMany extends AuthProblem {
  const AuthTooMany();

  @override
  String toString() => 'AuthTooMany';
}

/// The address has no account, and no new ones are opened.
final class AuthClosed extends AuthProblem {
  const AuthClosed();

  @override
  String toString() => 'AuthClosed';
}

/// Refused or failed for any other reason.
final class AuthFailed extends AuthProblem {
  const AuthFailed();

  @override
  String toString() => 'AuthFailed';
}
