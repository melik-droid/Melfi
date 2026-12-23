import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/providers.dart';
import '../data/repos/auto_backups_repo.dart';
import '../data/sync/supabase_server.dart';
import '../data/sync/sync_auth.dart';
import '../data/sync/sync_engine.dart';
import '../data/sync/sync_server.dart';
import '../data/sync/sync_store.dart';
import '../design/components/toast.dart';
import 'data_reset.dart';
import 'sync_config.dart';

/// Where sync stands. [waiting] means linked, online as far as known, with
/// something still to send.
enum SyncPhase {
  off,
  upToDate,
  waiting,
  offline,
  signedOut,
  updateRequired,
  full,
  failed,
}

/// What the app may show about sync.
@immutable
class SyncStatus {
  const SyncStatus({
    this.phase = SyncPhase.off,
    this.waiting = 0,
    this.lastSync,
  });

  final SyncPhase phase;

  /// How many records are still to be sent.
  final int waiting;

  /// When the last complete sync ended, or null before the first.
  final DateTime? lastSync;

  @override
  bool operator ==(Object other) =>
      other is SyncStatus &&
      other.phase == phase &&
      other.waiting == waiting &&
      other.lastSync == lastSync;

  @override
  int get hashCode => Object.hash(phase, waiting, lastSync);
}

/// The server to sync with; without one the app stays on the device.
final syncServerProvider = Provider<SyncServer?>((ref) {
  final supabase = ref.watch(supabaseProvider);
  if (supabase == null) return null;
  final (:client, :auth) = supabase;
  return SupabaseSyncServer(
    client,
    userId: () => auth.user?.id,
    freshen: auth.freshen,
  );
});

/// Done once it is known who is signed in on this device. Never fails; what
/// needs no session does not wait for it.
///
/// A session that is not the linked account's is what an app closed in the
/// middle of signing in or out leaves behind. It ends here, so that nobody is
/// signed in without knowing.
final sessionReadyProvider = Provider<Future<void>>((ref) async {
  final auth = ref.watch(syncAuthProvider);
  if (auth == null) return;
  final store = ref.watch(syncStoreProvider);
  try {
    await auth.restore();
    final user = auth.user;
    if (user == null) return;
    final (:account, :left) = await store.linked();
    if ((account != user.id || left) && auth.user == user) {
      await auth.signOut();
    }
  } catch (_) {
    // Then it stays, and without the right account it is of no use: every run
    // compares the two.
  }
});

/// The engine for [syncServerProvider], or null without a server.
final Provider<SyncEngine?> syncEngineProvider = Provider<SyncEngine?>((ref) {
  final server = ref.watch(syncServerProvider);
  if (server == null) return null;
  final ready = ref.watch(sessionReadyProvider);
  return SyncEngine(
    db: ref.watch(databaseProvider),
    store: ref.watch(syncStoreProvider),
    server: server,
    backups: ref.watch(autoBackupsRepoProvider),
    // The run waits for this, and this must not wait for a run: the reset
    // only asks for the generation that does, without waiting for it.
    onReplaced: () => ref.read(dataResetProvider)(),
    onChanged: () {
      if (ref.mounted) ref.read(toastProvider.notifier).dropUndo();
    },
    ready: () => ready,
  );
});

/// Counts the runs that brought changes, for what has to ask the account again
/// after one.
class SyncArrivals extends Notifier<int> {
  @override
  int build() => 0;

  void add() => state++;
}

final syncArrivalsProvider = NotifierProvider<SyncArrivals, int>(
  SyncArrivals.new,
);

/// Between two runs in the foreground.
const _interval = Duration(seconds: 30);

/// After the last local change, so that a burst of them goes at once.
const _settle = Duration(seconds: 2);

/// After the first failure in a row, the second, and so on; the last stays.
const _pauses = [
  Duration(seconds: 5),
  Duration(seconds: 15),
  Duration(seconds: 45),
  Duration(seconds: 135),
  Duration(seconds: 300),
];

/// Decides when the engine runs while an account is linked, and reports how it
/// went. Hiding the app sends what waits, and then nothing runs until it is
/// back.
class SyncService extends Notifier<SyncStatus> {
  SyncEngine? _engine;
  late SyncStore _store;

  String? _account;

  /// Counts the links, so that a run can tell that its account is gone.
  var _link = 0;

  /// Counts the sessions, so that a run can tell that its own is gone.
  var _session = 0;

  var _visible = true;
  var _failures = 0;

  /// The phase the last run failed with, or null.
  SyncPhase? _error;
  var _waiting = 0;
  DateTime? _lastSync;

  /// The run under way, and whether another one has to follow it.
  Future<void>? _flight;
  var _again = false;

  /// Whether the next run, or the one under way, is the last before the pause
  /// of a hidden app.
  var _lastAsked = false, _lastRunning = false;

  Timer? _next, _soon;
  StreamSubscription<int>? _waitingWatch, _changeWatch;
  StreamSubscription<AuthUser?>? _sessionWatch;

  /// No use in trying again by itself: the user has to act.
  bool get _stopped =>
      _error == SyncPhase.signedOut || _error == SyncPhase.updateRequired;

  @override
  SyncStatus build() {
    final engine = _engine = ref.watch(syncEngineProvider);
    _account = null;
    _flight = null;
    if (engine == null) return const SyncStatus();
    _store = ref.watch(syncStoreProvider);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _visible =
        lifecycle != AppLifecycleState.hidden &&
        lifecycle != AppLifecycleState.paused;
    // Hidden, not merely inactive; on the web that is a hidden tab.
    final listener = AppLifecycleListener(onHide: _hide, onShow: _show);
    final accounts = _store.watchAccount().listen(_follow);
    var disposed = false;
    if (ref.watch(syncAuthProvider) case final auth?) {
      // Not before: finding the kept session is not a change of it.
      ref.watch(sessionReadyProvider).then((_) {
        if (!disposed) _watchSession(auth);
      });
    }
    ref.onDispose(() {
      disposed = true;
      listener.dispose();
      unawaited(_sessionWatch?.cancel());
      unawaited(accounts.cancel());
      _leave();
    });
    return const SyncStatus();
  }

  /// Runs now, whatever pause or stop there is.
  Future<void> syncNow() {
    _failures = 0;
    return _sync();
  }

  /// Starts and stops with the linked account.
  void _follow(String? account) {
    _leave();
    _account = account;
    _error = null;
    _failures = 0;
    _waiting = 0;
    _lastSync = null;
    _publish();
    if (account == null) return;
    _waitingWatch = _store.watchWaiting().listen((waiting) {
      _waiting = waiting;
      _publish();
    });
    int? seen;
    _changeWatch = _store.watchChanges().listen((changes) {
      final more = seen != null && changes > seen!;
      seen = changes;
      if (more) _changedHere();
    });
    unawaited(_readLastSync(_link));
    if (_visible) unawaited(_sync(again: true));
  }

  void _watchSession(SyncAuth auth) {
    var seen = auth.user?.id;
    _sessionWatch = auth.watch().listen((user) {
      if (user?.id == seen) return;
      seen = user?.id;
      _session++;
      if (_account == null) return;
      // With the right user it goes on, whatever stopped it. With another one
      // the run ends before it asks the server, as signed out.
      _failures = 0;
      if (_visible) unawaited(_sync(again: true));
    });
  }

  void _leave() {
    _link++;
    _cancelTimers();
    unawaited(_waitingWatch?.cancel());
    unawaited(_changeWatch?.cancel());
  }

  void _cancelTimers() {
    _next?.cancel();
    _soon?.cancel();
  }

  void _changedHere() {
    if (!_visible || _failures > 0 || _stopped) return;
    _soon?.cancel();
    // A run under way may be past its push, so another has to follow it.
    _soon = Timer(_settle, () => unawaited(_sync(again: true)));
  }

  void _hide() {
    _visible = false;
    _cancelTimers();
    unawaited(_sendLast(_link));
  }

  /// What waits would otherwise stay here until the app is opened again.
  Future<void> _sendLast(int link) async {
    if (_account == null || _stopped) return;
    try {
      // Not [_waiting], which may be about to hear of a change.
      if ((await _store.waiting()).isEmpty) return;
    } catch (_) {
      return;
    }
    if (!ref.mounted || link != _link || _visible) return;
    _lastAsked = true;
    await _sync(again: true);
  }

  void _show() {
    _visible = true;
    _lastAsked = false;
    _failures = 0;
    // A run that was cut off while hidden fails without a word.
    unawaited(_sync(again: _lastRunning));
  }

  /// Calls made during a run share it; with [again], one more follows.
  Future<void> _sync({bool again = false}) {
    if (_account == null) return Future.value();
    if (_flight case final flight?) {
      _again |= again;
      return flight;
    }
    return _flight = _run().whenComplete(() {
      _flight = null;
      _schedule();
    });
  }

  Future<void> _run() async {
    bool failed;
    do {
      failed = false;
      _again = false;
      _lastRunning = _lastAsked;
      _lastAsked = false;
      _cancelTimers();
      final link = _link;
      final session = _session;
      SyncPhase? error;
      bool changed;
      try {
        changed = await _engine!.run();
      } catch (e) {
        // Not logged: what is not a SyncException may quote records.
        error = switch (e) {
          SyncOffline() => SyncPhase.offline,
          SyncSignedOut() => SyncPhase.signedOut,
          SyncUpdateRequired() => SyncPhase.updateRequired,
          SyncAccountFull() => SyncPhase.full,
          _ => SyncPhase.failed,
        };
        // It may have written before it failed.
        changed = _engine!.takeChanges();
      }
      if (!ref.mounted) return;
      if (changed) await _refresh();
      if (!ref.mounted) return;
      // The account or the session it ran for may be gone.
      if (link != _link || session != _session) continue;
      // Nobody is there to see it, and the app's return runs anew.
      if (error != null && _lastRunning) continue;
      failed = error != null;
      _error = error;
      if (error == null) {
        _failures = 0;
        await _readLastSync(link);
      } else {
        _failures++;
        _soon?.cancel();
        _publish();
      }
    } while (_again && !failed && (_visible || _lastAsked) && ref.mounted);
    _lastRunning = false;
  }

  Future<void> _refresh() async {
    ref.read(syncArrivalsProvider.notifier).add();
    try {
      await ref.read(dataRefreshProvider)();
    } catch (_) {
      // The next change or start reads them.
    }
  }

  Future<void> _readLastSync(int link) async {
    DateTime? lastSync;
    try {
      lastSync = await _store.lastSync();
    } catch (_) {
      lastSync = _lastSync;
    }
    if (!ref.mounted || link != _link) return;
    _lastSync = lastSync;
    _publish();
  }

  void _schedule() {
    _next?.cancel();
    if (!ref.mounted || _account == null || !_visible || _stopped) return;
    final pause = _failures == 0
        ? _interval
        : _pauses[min(_failures, _pauses.length) - 1];
    _next = Timer(pause, () => unawaited(_sync()));
  }

  void _publish() {
    state = _account == null
        ? const SyncStatus()
        : SyncStatus(
            phase:
                _error ??
                (_waiting > 0 ? SyncPhase.waiting : SyncPhase.upToDate),
            waiting: _waiting,
            lastSync: _lastSync,
          );
  }
}

final syncServiceProvider = NotifierProvider<SyncService, SyncStatus>(
  SyncService.new,
);
