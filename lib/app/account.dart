/// The user's account: whether this device is in it, and the way in and out.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/providers.dart';
import '../data/repos/auto_backups_repo.dart';
import '../data/sync/account_switch.dart';
import '../data/sync/sync_auth.dart';
import '../data/sync/sync_server.dart';
import '../data/sync/sync_store.dart';
import 'data_reset.dart';
import 'language.dart';
import 'sync_config.dart';
import 'sync_service.dart';

/// What links this device to an account, or null without a server.
final accountSwitchProvider = Provider<AccountSwitch?>((ref) {
  final server = ref.watch(syncServerProvider);
  final engine = ref.watch(syncEngineProvider);
  if (server == null || engine == null) return null;
  return AccountSwitch(
    db: ref.watch(databaseProvider),
    store: ref.watch(syncStoreProvider),
    server: server,
    backups: ref.watch(autoBackupsRepoProvider),
    engine: engine,
    onReplaced: () => ref.read(dataResetProvider)(),
    language: () => ref.read(localeProvider).languageCode,
  );
});

enum AccountState {
  /// Never linked, or the user signed out. In the second case the link is still
  /// there and changes go on being noted; `SyncStore.account` tells the two
  /// apart.
  off,

  /// Linked and signed in, also while the kept session is still being read.
  on,

  /// Linked, but the session ended without the user asking for it.
  ended,
}

typedef AccountStatus = ({AccountState state, String? email});

const AccountStatus _noAccount = (state: AccountState.off, email: null);

/// Where this device stands with its account. The address is there while
/// signed in.
class AccountNotifier extends Notifier<AccountStatus> {
  SyncAuth? _auth;
  late SyncStore _store;
  SyncLink _link = (account: null, left: false);
  var _ready = false;

  @override
  AccountStatus build() {
    final auth = _auth = ref.watch(syncAuthProvider);
    if (auth == null) return _noAccount;
    _store = ref.watch(syncStoreProvider);
    _link = (account: null, left: false);
    _ready = false;
    var disposed = false;
    final links = _store.watchLinked().listen((link) {
      _link = link;
      _publish();
    });
    final sessions = auth.watch().listen((_) => _publish());
    ref.watch(sessionReadyProvider).then((_) {
      if (disposed) return;
      _ready = true;
      _publish();
    });
    ref.onDispose(() {
      disposed = true;
      unawaited(links.cancel());
      unawaited(sessions.cancel());
    });
    return _noAccount;
  }

  void _publish() {
    final (:account, :left) = _link;
    final user = _auth?.user;
    state = account == null || left
        ? _noAccount
        : user?.id == account
        ? (state: AccountState.on, email: user!.email)
        : (state: _ready ? AccountState.ended : AccountState.on, email: null);
  }

  /// Ends the session on this device. The records and the link stay, and what
  /// changes waits for the next time. Done even offline.
  Future<void> signOut() async {
    final auth = _auth;
    if (auth == null) return;
    try {
      // First, or it would look for a moment as if the session had ended.
      await _store.leave(true);
    } catch (_) {
      // Then it says that the session ended, which is true as well.
    }
    await auth.signOut();
  }

  /// Without an answer it asks once more, as only that may have been lost. If
  /// the server then knows no account behind a session that is still here, it
  /// was.
  static Future<void> _delete(
    SyncServer server,
    String account,
    SyncAuth auth,
  ) async {
    try {
      await server.of(account).deleteAccount();
    } on SyncOffline {
      try {
        await server.of(account).deleteAccount();
      } on SyncSignedOut {
        // Signed out here, or another tab in another account: says nothing.
        if (auth.user?.id != account) rethrow;
      }
    }
  }

  /// Deletes the linked account with all it holds, then lets go of it here.
  /// The records on this device stay. Throws a [SyncException], with nothing
  /// changed here.
  Future<void> deleteAccount() async {
    final auth = _auth;
    final server = ref.read(syncServerProvider);
    if (auth == null || server == null) throw const SyncSignedOut();
    final store = _store;
    final account = await store.account();
    if (account == null) throw const SyncSignedOut();
    await _delete(server, account, auth);
    // It is gone, so neither step may keep the other from happening, nor may
    // the user's leaving the page.
    try {
      await store.unlinkFrom(account);
    } catch (_) {
      // Still linked, but to nothing: it says that the session ended.
    }
    try {
      if (auth.user?.id == account) await auth.signOut();
    } catch (_) {
      // The server knows no such session any more.
    }
  }
}

final accountProvider = NotifierProvider<AccountNotifier, AccountStatus>(
  AccountNotifier.new,
);

/// Where signing in stands.
@immutable
sealed class SignInState {
  const SignInState();
}

/// Asks for the address.
final class SignInEmail extends SignInState {
  const SignInEmail({this.email = '', this.busy = false, this.problem});

  /// What was entered last.
  final String email;
  final bool busy;
  final AuthProblem? problem;
}

/// Asks for the code that went to [email].
final class SignInCode extends SignInState {
  const SignInCode({
    required this.email,
    required this.resendAt,
    this.busy = false,
    this.problem,
  });

  final String email;
  final bool busy;
  final AuthProblem? problem;

  /// When another code may be asked for.
  final DateTime resendAt;
}

/// Reads the account's records, and links when there is nothing to ask.
final class SignInReading extends SignInState {
  const SignInReading({this.count = 0, this.total});

  final int count;

  /// How many there are, or null while that is not known. [count] can pass it.
  final int? total;
}

/// Both sides hold the user's own records: which one stays? Also asked when the
/// device is linked to another account and this one has none, [account] being
/// empty then; keeping that side starts both afresh.
final class SignInChoice extends SignInState {
  const SignInChoice({
    required this.device,
    required this.account,
    this.busy = false,
    this.failed = false,
  });

  final SideSummary device, account;
  final bool busy;

  /// The last choice could not be carried out, as the account had changed.
  /// Both sides are as they are now, and the user has to choose again.
  final bool failed;
}

/// Why signing in stopped behind the code.
enum StopReason {
  offline,

  /// The account has records of a newer app. Trying again does not help.
  updateRequired,

  /// The records here are more than an account holds.
  full,
  failed,
}

/// Reading or linking broke. The session is kept, so that [SignIn.retry] goes
/// on from there.
final class SignInStopped extends SignInState {
  const SignInStopped({required this.why, this.hasRecords = false});

  final StopReason why;

  /// Whether the account is known to have records of the user's. Without it
  /// there may be none, or none came to tell.
  final bool hasRecords;
}

/// This device is linked and signed in.
final class SignInDone extends SignInState {
  const SignInDone({required this.newAccount});

  /// Whether the account held nothing before.
  final bool newAccount;
}

/// How long until another code may be asked for.
const _resendPause = Duration(seconds: 60);

/// One try at signing in, from the code on.
class _Attempt {
  /// The user turned away from it. Nothing it still does may show or link.
  var over = false;

  /// Whose code was accepted. While it is set, the session is this try's to
  /// end; without a link nobody may stay signed in.
  AuthUser? user;

  AccountComparison? comparison;

  /// See [SignInStopped.hasRecords].
  var hasRecords = false;

  /// The side to keep, once the user chose it.
  bool? keepDevice;

  /// A choice came to nothing because the account had changed.
  var failed = false;

  /// The step that links is under way. It cannot be called off, only waited
  /// for.
  var linking = false;

  /// What is running for it. Never fails.
  Future<void> work = Future.value();
}

/// Tries that were left and still have a session to end. The next one waits for
/// them, so that they do not end its session instead.
class _Exits {
  Future<void> last = Future.value();
}

final _exitsProvider = Provider<_Exits>((ref) => _Exits());

/// The code sent last, until it was used. It outlives the page: the server
/// refuses another within a minute, and this one still works.
class _Sent {
  String? email;
  DateTime? resendAt;
}

final _sentProvider = Provider<_Sent>((ref) => _Sent());

/// Signing in, from the address to the linked device. The pages of the settings
/// and the first launch both show it; only where there is a [SyncAuth].
///
/// Until [SignInDone] nothing here has changed, and leaving, by [cancel] or by
/// closing the page, ends the session. The one exception is the step that
/// links: once begun it is waited for, and if it succeeds the user is in.
///
/// Another tab can sign in or out, link or unlink at any moment. So who is
/// signed in and what is linked is looked at anew at every step, and
/// [AccountSwitch.link] compares both once more as it writes.
class SignIn extends Notifier<SignInState> {
  late SyncAuth _auth;
  late SyncStore _store;
  late AccountSwitch _switch;
  late _Exits _exits;
  late _Sent _sent;
  late Future<void> _ready;

  var _email = '';
  var _attempt = _Attempt();

  @override
  SignInState build() {
    _auth = ref.watch(syncAuthProvider)!;
    _store = ref.watch(syncStoreProvider);
    _switch = ref.watch(accountSwitchProvider)!;
    _exits = ref.watch(_exitsProvider);
    _sent = ref.watch(_sentProvider);
    _ready = ref.watch(sessionReadyProvider);
    _attempt = _Attempt();
    ref.onDispose(() => unawaited(_leave(_attempt)));
    return SignInEmail(email: _email);
  }

  /// Sends a code to [email], unless one is there that was sent less than a
  /// minute ago. Does nothing while busy or past the address.
  Future<void> sendCode(String email) async {
    if (state case SignInEmail(busy: false)) {
      _email = email.trim();
      if (_sent case _Sent(email: final sent, :final resendAt?)
          when sent == _email && ref.read(clockProvider)().isBefore(resendAt)) {
        state = SignInCode(email: _email, resendAt: resendAt);
        return;
      }
      final attempt = _attempt;
      state = SignInEmail(email: _email, busy: true);
      final problem = await _send();
      if (attempt.over) return;
      state = problem == null
          ? SignInCode(email: _email, resendAt: _nextSend())
          : SignInEmail(email: _email, problem: problem);
    }
  }

  /// Sends another code to the same address, once it is time.
  Future<void> resend() async {
    if (state case SignInCode(busy: false, :final resendAt)
        when !ref.read(clockProvider)().isBefore(resendAt)) {
      final attempt = _attempt;
      state = SignInCode(email: _email, resendAt: resendAt, busy: true);
      final problem = await _send();
      if (attempt.over) return;
      state = SignInCode(
        email: _email,
        resendAt: problem == null ? _nextSend() : resendAt,
        problem: problem,
      );
    }
  }

  Future<AuthProblem?> _send() async {
    if (!_email.contains('@')) return const AuthBadEmail();
    try {
      final email = _email;
      await _auth.sendCode(email);
      _sent
        ..email = email
        ..resendAt = _nextSend();
      return null;
    } catch (e) {
      return e is AuthProblem ? e : const AuthFailed();
    }
  }

  DateTime _nextSend() => ref.read(clockProvider)().add(_resendPause);

  /// Signs in with [code] and goes on to the account. Does nothing with fewer
  /// than six digits, or while busy.
  Future<void> submit(String code) async {
    final digits = code.replaceAll(RegExp(r'\D'), '');
    if (state case SignInCode(busy: false, :final resendAt)
        when digits.length >= 6) {
      state = SignInCode(email: _email, resendAt: resendAt, busy: true);
      await _work((attempt) => _verify(attempt, digits, resendAt));
    }
  }

  Future<void> _verify(
    _Attempt attempt,
    String digits,
    DateTime resendAt,
  ) async {
    final email = _email;
    final AuthUser user;
    AuthUser? before;
    try {
      await _ready;
      await _exits.last;
      // A database copied from another device came with the name of that one.
      // Before the code and not after it: the session is all the engine and
      // the other tabs wait for, and the app can be closed right behind it.
      await _store.renewDevice();
      if (attempt.over) return;
      before = _auth.user;
      user = await _auth.verify(email, digits);
    } catch (e) {
      if (attempt.over) return;
      state = SignInCode(
        email: _email,
        resendAt: resendAt,
        problem: e is AuthProblem ? e : const AuthFailed(),
      );
      return;
    }
    // A code works once, also for someone who has turned away by now. Another
    // may have gone out since, to another address.
    if (_sent.email == email) _sent.email = null;
    if (attempt.over) {
      // Another tab was in this account already, and stays there.
      if (before?.id != user.id) await _endSession(user);
      return;
    }
    attempt.user = user;
    await _enter(attempt);
  }

  /// Everything after the code. [retry] runs it again, so each step first looks
  /// at how things are now.
  Future<void> _enter(_Attempt attempt) async {
    final user = attempt.user!;
    try {
      final linked = await _store.account();
      if (attempt.over) return;
      if (_auth.user?.id != user.id) throw const SyncSignedOut();
      if (linked == user.id) {
        // The account this device was in, or another tab was faster.
        attempt.linking = true;
        await _store.leave(false);
        _finish(attempt, newAccount: false);
        // A new session is reason enough for it to run. This is for one that
        // the server had refused although the device still held it.
        if (ref.mounted) {
          unawaited(ref.read(syncServiceProvider.notifier).syncNow());
        }
        return;
      }

      var comparison = attempt.comparison;
      if (comparison == null) {
        state = const SignInReading();
        comparison = attempt.comparison = await _switch.compare(
          onProgress: (count, total) {
            // What every account starts with fits on the first page, and is
            // told apart by the comparison right behind it.
            attempt.hasRecords |= count > 0;
            if (attempt.over) return;
            state = SignInReading(count: count, total: total);
          },
        );
        attempt.hasRecords = comparison.account.own;
        if (attempt.over) return;
        // Another tab was in between: these are someone else's.
        if (comparison.userId != user.id) throw const SyncSignedOut();
      }
      final ask = comparison.choice == LinkChoice.ask;
      final keepDevice = ask ? attempt.keepDevice : comparison.keepDevice;
      if (keepDevice == null) {
        state = _choice(comparison, failed: attempt.failed);
        return;
      }
      await _switch.link(
        user.id,
        keepDevice: keepDevice,
        comparison: comparison,
        goOn: () => attempt.linking = !attempt.over,
      );
      _finish(attempt, newAccount: comparison.set.epoch == 0);
    } catch (e) {
      await _broke(attempt, user, e);
    } finally {
      attempt.linking = false;
    }
  }

  Future<void> _broke(_Attempt attempt, AuthUser user, Object error) async {
    // Linked all the same, when only what follows it failed.
    if (attempt.linking && await _isLinked(user)) {
      return _finish(attempt, newAccount: attempt.comparison?.set.epoch == 0);
    }
    if (attempt.over) return;
    if (error is SyncSignedOut) {
      // Over for good: a code works once, so it takes a new one.
      attempt.over = true;
      await _endSession(user);
      if (!_isCurrent(attempt)) return;
      _attempt = _Attempt();
      state = SignInEmail(email: _email, problem: const AuthFailed());
      return;
    }
    final chosen = attempt.keepDevice != null;
    final outdated = error is AccountChanged;
    if (!chosen || outdated || error is SyncAccountFull) {
      // Nobody was asked about what the account may hold by the next try, and
      // what does not fit now will not fit then: the other side might.
      attempt
        ..comparison = null
        ..keepDevice = null;
    }
    if (chosen && outdated) {
      attempt
        ..failed = true
        ..linking = false;
      return _enter(attempt);
    }
    state = SignInStopped(
      why: switch (error) {
        SyncOffline() => StopReason.offline,
        SyncUpdateRequired() => StopReason.updateRequired,
        SyncAccountFull() => StopReason.full,
        _ => StopReason.failed,
      },
      hasRecords: attempt.hasRecords,
    );
  }

  /// Keeps one side and links the device.
  Future<void> choose({required bool keepDevice}) async {
    if (state case SignInChoice(busy: false)) {
      _attempt.keepDevice = keepDevice;
      state = _choice(_attempt.comparison!, busy: true);
      await _work(_enter);
    }
  }

  /// Goes on where it stopped, without a new code. When the session is over, it
  /// goes back to the address.
  Future<void> retry() async {
    if (state is! SignInStopped) return;
    final comparison = _attempt.comparison;
    state = comparison == null
        ? const SignInReading()
        : _choice(comparison, busy: true);
    await _work(_enter);
  }

  /// One step back: to the address, which stays filled in. From the code on
  /// that is [cancel].
  void back() => unawaited(cancel());

  /// Ends the session, with everything as it was before. If the device is being
  /// linked at this moment, it waits for that: [SignInDone] then means that the
  /// user is in all the same. It does not wait for an account being read.
  Future<void> cancel() async {
    if (state is SignInDone) return;
    final attempt = _attempt;
    if (attempt.linking) {
      await _leave(attempt);
      // Done, or left meanwhile.
      if (!_isCurrent(attempt)) return;
    }
    _attempt = _Attempt();
    state = SignInEmail(email: _email);
    await _leave(attempt);
  }

  Future<void> _work(Future<void> Function(_Attempt attempt) step) {
    final attempt = _attempt;
    return attempt.work = step(attempt);
  }

  bool _isCurrent(_Attempt attempt) =>
      ref.mounted && identical(_attempt, attempt);

  void _finish(_Attempt attempt, {required bool newAccount}) {
    // From here on the session is the device's.
    attempt.user = null;
    if (!_isCurrent(attempt)) return;
    _attempt = _Attempt();
    state = SignInDone(newAccount: newAccount);
  }

  /// Ends [attempt], and its session unless it has linked the device. Works
  /// without the notifier, which may be gone.
  Future<void> _leave(_Attempt attempt) {
    attempt.over = true;
    final left = _undo(attempt);
    _exits.last = Future.wait([_exits.last, left.then((_) => attempt.work)]);
    return left;
  }

  Future<void> _undo(_Attempt attempt) async {
    // A session goes at once, which also stops what is running. Only the step
    // that links has to end first.
    if (attempt.linking) await attempt.work;
    if (attempt.user case final user?) {
      // Whatever still waits for the server finds that this is over.
      if (!await _isLinked(user)) await _endSession(user);
    } else {
      // A code on its way still brings a session, and ends it.
      await attempt.work;
    }
  }

  /// Whether this device is in [user]'s account. One that was signed out of is
  /// still linked, but nobody is in it.
  Future<bool> _isLinked(AuthUser user) async {
    try {
      final (:account, :left) = await _store.linked();
      return account == user.id && !left;
    } catch (_) {
      return false;
    }
  }

  Future<void> _endSession(AuthUser user) async {
    // Another tab may have signed in since.
    if (_auth.user?.id != user.id) return;
    try {
      await _auth.signOut();
    } catch (_) {
      // The next start does it.
    }
  }

  static SignInChoice _choice(
    AccountComparison comparison, {
    bool busy = false,
    bool failed = false,
  }) => SignInChoice(
    device: comparison.device,
    account: comparison.account,
    busy: busy,
    failed: failed,
  );
}

final signInProvider = NotifierProvider.autoDispose<SignIn, SignInState>(
  SignIn.new,
);
