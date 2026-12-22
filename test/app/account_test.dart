import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState, Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/app/account.dart';
import 'package:melfi/app/data_replacement.dart';
import 'package:melfi/app/data_reset.dart';
import 'package:melfi/app/language.dart';
import 'package:melfi/app/sync_service.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/data/repos/accounts_repo.dart';
import 'package:melfi/data/sync/sync_auth.dart';
import 'package:melfi/data/sync/sync_server.dart';
import 'package:melfi/data/sync/sync_store.dart';
import 'package:melfi/features/recurring/recurring_model.dart';

import '../support/account.dart';
import '../support/db.dart';
import '../support/fake_sync_auth.dart';
import '../support/fake_sync_server.dart';

const _ayse = 'ayse@example.com', _bora = 'bora@example.com';
const _code = '482915';
final _a = FakeSyncAuth.idOf(_ayse), _b = FakeSyncAuth.idOf(_bora);
final _start = DateTime(2026, 12, 22, 9);

AuthUser _user(String email) =>
    AuthUser(id: FakeSyncAuth.idOf(email), email: email);

/// One device with the app's providers, all inside [async].
class _World {
  _World(this.async) {
    server = FakeSyncServer(clock: () => _start.add(async.elapsed));
    server.before = (call) async {
      calls.add(call);
      await hook?.call(call);
    };
    auth.before = (call) async {
      calls.add(call);
      await hook?.call(call);
    };
    db = testDb(
      clock: () {
        onClock?.call();
        return _start.add(async.elapsed);
      },
    );
    store = SyncStore(db);
  }

  final FakeAsync async;
  late final FakeSyncServer server;
  late final AppDatabase db;
  late final SyncStore store;
  final auth = FakeSyncAuth();

  /// Everything asked of the server and of sign-in, in order.
  final calls = <String>[];
  Future<void> Function(String call)? hook;

  /// Run whenever the database asks for the time, as it does for a backup.
  void Function()? onClock;

  late ProviderContainer app;
  ProviderSubscription<SignInState>? _page;
  final states = <SignInState>[];

  /// The app as it runs, up to where nothing more happens by itself.
  void open({Future<void> Function()? onReset}) {
    app = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        ...syncOverrides(auth, server),
        localeProvider.overrideWithValue(const Locale('en')),
        if (onReset != null) dataResetProvider.overrideWithValue(onReset),
      ],
    );
    app
      ..listen(syncServiceProvider, (_, _) {})
      ..listen(accountProvider, (_, _) {});
    pass(0);
  }

  void openPage() {
    _page = app.listen(
      signInProvider,
      (_, state) => states.add(state),
      fireImmediately: true,
    );
  }

  void closePage() {
    _page?.close();
    pass(0);
  }

  SignIn get signIn => app.read(signInProvider.notifier);
  SignInState get state => app.read(signInProvider);
  AccountStatus get account => app.read(accountProvider);
  SyncStatus get sync => app.read(syncServiceProvider);
  SyncLink get linked => wait(store.linked());

  /// Opens the page and comes as far as the accepted code.
  void enter(String email, {bool settle = true}) {
    openPage();
    wait(signIn.sendCode(email));
    unawaited(signIn.submit(_code));
    if (settle) pass(0);
  }

  void own([String name = 'Kasa']) =>
      wait(AccountsRepo(db).add(name: name, balanceKurus: 500));

  /// The names of the user's bank accounts here, and in the account [id].
  Set<String> get here => {
    for (final row in wait(db.select(db.accounts).get()))
      if (row.kind != 'cash') row.name,
  };
  Set<Object?> held(String id) => {
    for (final r in wait(
      server.as(id).pull(schema: db.schemaVersion, after: 0),
    ).records)
      if (r.kind == 'accounts' && r.data['kind'] != 'cash') r.data['name'],
  };

  Set<String> get backups => {
    for (final row in wait(db.select(db.autoBackups).get())) row.reason,
  };

  void full(String email, {int records = 1}) {
    wait(wait(accountOf(server, email, records: records)).db.close());
    calls.clear();
  }

  /// Links this device to [email]'s account, with "Kasa" in it, signed in.
  void link(String email) {
    own();
    enter(email);
    expect(state, isA<SignInDone>());
    closePage();
    states.clear();
    calls.clear();
  }

  T wait<T>(Future<T> future) {
    late T result;
    (Object, StackTrace)? failure;
    var done = false;
    unawaited(
      future.then(
        (value) {
          result = value;
          done = true;
        },
        onError: (Object error, StackTrace stack) {
          failure = (error, stack);
          done = true;
        },
      ),
    );
    pass(0);
    expect(done, isTrue, reason: 'still waiting');
    if (failure case (final error, final stack)) {
      Error.throwWithStackTrace(error, stack);
    }
    return result;
  }

  void pass(int seconds) {
    async
      ..elapse(Duration(seconds: seconds))
      ..flushMicrotasks();
  }

  /// The device is in [id]'s account with a session, or in none without one.
  void expectWhole(String? id, {String? reason}) {
    expect(linked.account, id, reason: reason);
    expect(auth.user?.id, id, reason: reason);
  }

  void close() {
    app.dispose();
    pass(0);
    wait(db.close());
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  void scenario(String name, void Function(_World world) body) {
    test(name, () {
      fakeAsync((async) {
        final world = _World(async);
        body(world);
        world.close();
      });
    });
  }

  group('at the start', () {
    scenario('without anything it is off', (world) {
      world.open();
      expect(world.account, (state: AccountState.off, email: null));
      expect(world.calls, ['restore']);
    });

    scenario('the kept session of the linked account goes on', (world) {
      world.wait(world.store.link(_a));
      world.full(_ayse);
      world.auth.kept = _user(_ayse);
      world.open();
      expect(world.account, (state: AccountState.on, email: _ayse));
      // Finding the session is no reason for a second run.
      expect(world.calls, ['restore', 'pull']);
      expect(world.sync.phase, SyncPhase.upToDate);
    });

    scenario('linked without a session, it has ended', (world) {
      world.wait(world.store.link(_a));
      world.open();
      expect(world.account, (state: AccountState.ended, email: null));
      expect(world.sync.phase, SyncPhase.signedOut);
      expect(world.calls, ['restore']);
    });

    scenario('a session without a link is signed out', (world) {
      world.own();
      world.auth.kept = _user(_ayse);
      world.open();
      world.expectWhole(null);
      expect(world.here, {'Kasa'});
    });

    scenario('a session of another account is signed out', (world) {
      world.wait(world.store.link(_a));
      world.auth.kept = _user(_bora);
      world.open();
      expect(world.auth.user, isNull);
      expect(world.linked, (account: _a, left: false));
      expect(world.calls, ['restore', 'signOut']);
    });

    scenario('closed while signing out, it is out', (world) {
      world.wait(world.store.link(_a));
      world.wait(world.store.leave(true));
      world.auth.kept = _user(_ayse);
      world.open();
      expect(world.auth.user, isNull);
      expect(world.account.state, AccountState.off);
    });

    scenario('nothing waits for a session that is slow to read', (world) {
      world.full(_ayse);
      world.wait(world.store.link(_a));
      world.auth.kept = _user(_ayse);
      final release = Completer<void>();
      world.hook = (call) async {
        if (call == 'restore') await release.future;
      };
      world.open();
      var written = -1;
      unawaited(
        world.app.read(generationProvider.future).then((n) => written = n),
      );
      world.pass(3);
      expect(written, 0);
      // Not called ended, nor signed out, before that is known.
      expect(world.account, (state: AccountState.on, email: null));
      expect(world.sync.phase, isNot(SyncPhase.signedOut));
      expect(world.calls, ['restore']);

      release.complete();
      world.pass(0);
      expect(world.account, (state: AccountState.on, email: _ayse));
      expect(world.sync.phase, SyncPhase.upToDate);
      expect(world.here, {'Banka 1'});
    });
  });

  group('a session that changes elsewhere', () {
    scenario('stops sync without a call, and starts it again', (world) {
      world
        ..open()
        ..link(_ayse);
      world.auth.become(null);
      world.pass(0);
      expect(world.account.state, AccountState.ended);
      expect(world.sync.phase, SyncPhase.signedOut);
      world.own('Yeni');
      world.pass(3600);
      expect(world.calls, isEmpty);

      world.auth.become(_user(_ayse));
      world.pass(0);
      expect(world.account, (state: AccountState.on, email: _ayse));
      expect(world.sync.phase, SyncPhase.upToDate);
      expect(world.held(_a), {'Kasa', 'Yeni'});
    });

    scenario('another account gets nothing of this one', (world) {
      world
        ..open()
        ..link(_ayse)
        ..full(_bora);
      world.auth.become(_user(_bora));
      world.own('Yeni');
      world.pass(3600);
      expect(world.calls, isEmpty);
      expect(world.held(_b), {'Banka 1'});
      expect(world.here, {'Kasa', 'Yeni'});
      expect(world.account.state, AccountState.ended);
    });

    scenario('back during the run that found it gone, it runs again', (world) {
      world
        ..open()
        ..link(_ayse);
      final release = Completer<void>();
      world.hook = (_) async {
        await release.future;
        throw const SyncSignedOut();
      };
      world.pass(30);
      expect(world.calls, ['pull']);
      world.auth.become(null);
      world.auth.become(_user(_ayse));
      world.pass(0);
      world.hook = null;
      release.complete();
      world.pass(0);
      expect(world.sync.phase, SyncPhase.upToDate);
    });
  });

  group('the code', () {
    scenario('is sent to the address, which stays', (world) {
      world
        ..open()
        ..openPage();
      expect((world.state as SignInEmail).email, '');
      final release = Completer<void>();
      world.hook = (_) => release.future;
      unawaited(world.signIn.sendCode(' $_ayse '));
      expect((world.state as SignInEmail).busy, isTrue);
      unawaited(world.signIn.sendCode(_ayse));
      release.complete();
      world.pass(0);

      expect(world.auth.sent, [_ayse]);
      final state = world.state as SignInCode;
      expect((state.email, state.busy, state.problem), (_ayse, false, null));
      expect(state.resendAt, _start.add(const Duration(seconds: 60)));

      world.signIn.back();
      world.pass(0);
      expect((world.state as SignInEmail).email, _ayse);
      expect(world.calls, isNot(contains('signOut')));
    });

    scenario('problems keep the address', (world) {
      world
        ..open()
        ..openPage()
        ..auth.offline = true;
      world.wait(world.signIn.sendCode(_ayse));
      var state = world.state as SignInEmail;
      expect((state.email, state.busy), (_ayse, false));
      expect(state.problem, isA<AuthOffline>());

      world.wait(world.signIn.sendCode('ayse'));
      state = world.state as SignInEmail;
      expect(state.email, 'ayse');
      expect(state.problem, isA<AuthBadEmail>());
    });

    scenario('another one only after 60 seconds', (world) {
      world
        ..open()
        ..openPage();
      world.wait(world.signIn.sendCode(_ayse));
      world.pass(59);
      world.wait(world.signIn.resend());
      expect(world.auth.sent, hasLength(1));

      world.pass(1);
      world.auth.offline = true;
      world.wait(world.signIn.resend());
      expect((world.state as SignInCode).problem, isA<AuthOffline>());
      world.auth.offline = false;
      world.wait(world.signIn.resend());
      expect(world.auth.sent, hasLength(2));
      expect(
        (world.state as SignInCode).resendAt,
        _start.add(const Duration(seconds: 120)),
      );
    });

    scenario('the same address again leads to the code that was sent', (world) {
      world
        ..full(_bora)
        ..own()
        ..open()
        ..openPage();
      world.wait(world.signIn.sendCode(_ayse));
      final resendAt = (world.state as SignInCode).resendAt;
      world.wait(world.signIn.cancel());
      world.closePage();
      world
        ..pass(20)
        ..openPage();
      world.wait(world.signIn.sendCode(' $_ayse'));
      expect((world.state as SignInCode).resendAt, resendAt);
      expect(world.auth.sent, hasLength(1));

      // Another address gets its own, and so does this one after a minute.
      world.wait(world.signIn.cancel());
      world.wait(world.signIn.sendCode(_bora));
      expect(world.auth.sent, [_ayse, _bora]);
      world.wait(world.signIn.cancel());
      world.pass(60);
      world.wait(world.signIn.sendCode(_bora));
      expect(world.auth.sent, [_ayse, _bora, _bora]);

      // A code works once.
      world.wait(world.signIn.submit(_code));
      expect(world.state, isA<SignInChoice>());
      world.wait(world.signIn.cancel());
      world.wait(world.signIn.sendCode(_bora));
      expect(world.auth.sent, hasLength(4));
    });

    scenario('needs six digits, and goes once', (world) {
      world
        ..open()
        ..openPage();
      world.wait(world.signIn.sendCode(_ayse));
      world.calls.clear();
      world.wait(world.signIn.submit('48291'));
      expect(world.calls, isEmpty);

      final release = Completer<void>();
      world.hook = (_) => release.future;
      unawaited(world.signIn.submit('482 915'));
      world.pass(0);
      expect((world.state as SignInCode).busy, isTrue);
      unawaited(world.signIn.submit(_code));
      world.pass(0);
      expect(world.calls, ['verify']);
      world.hook = null;
      release.complete();
      world.pass(0);
      expect(world.state, isA<SignInDone>());
    });

    scenario('wrong, then right', (world) {
      world
        ..open()
        ..openPage();
      world.wait(world.signIn.sendCode(_ayse));
      final resendAt = (world.state as SignInCode).resendAt;
      world.wait(world.signIn.submit('111111'));
      final state = world.state as SignInCode;
      expect(state.problem, isA<AuthWrongCode>());
      expect((state.busy, state.resendAt), (false, resendAt));
      world.expectWhole(null);
      world.wait(world.signIn.submit(_code));
      expect(world.state, isA<SignInDone>());
    });
  });

  group('linking', () {
    scenario('own records go to an empty account', (world) {
      world
        ..open()
        ..own()
        ..enter(_ayse);
      expect((world.state as SignInDone).newAccount, isTrue);
      world.expectWhole(_a);
      expect(world.held(_a), {'Kasa'});
      expect(world.account, (state: AccountState.on, email: _ayse));
      expect(world.sync.phase, SyncPhase.upToDate);

      world.closePage();
      world.pass(60);
      world.expectWhole(_a);
    });

    scenario('an empty device takes a full account', (world) {
      world
        ..full(_ayse, records: 3)
        ..open()
        ..enter(_ayse);
      expect((world.state as SignInDone).newAccount, isFalse);
      expect(world.states.whereType<SignInChoice>(), isEmpty);
      final read = world.states.whereType<SignInReading>().last;
      expect(read.total, isNotNull);
      expect(read.count, read.total);
      expect(world.here, {'Banka 1', 'Banka 2', 'Banka 3'});
      world.expectWhole(_a);
    });

    for (final keepDevice in [true, false]) {
      scenario('with records on both sides it asks: $keepDevice', (world) {
        world
          ..full(_ayse, records: 2)
          ..open()
          ..own()
          ..enter(_ayse);
        final choice = world.state as SignInChoice;
        expect((choice.device.records, choice.account.records), (1, 2));
        expect((choice.busy, choice.failed), (false, false));
        expect(world.linked.account, isNull);
        expect(world.here, {'Kasa'});

        unawaited(world.signIn.choose(keepDevice: keepDevice));
        expect((world.state as SignInChoice).busy, isTrue);
        world.pass(0);
        expect((world.state as SignInDone).newAccount, isFalse);
        final kept = keepDevice ? {'Kasa'} : {'Banka 1', 'Banka 2'};
        expect(world.here, kept);
        expect(world.held(_a), kept);
        expect(world.backups, {keepDevice ? 'kept_device' : 'kept_account'});
        world.expectWhole(_a);
      });
    }

    scenario('the linked account again goes on without a question', (world) {
      world
        ..open()
        ..link(_ayse);
      world.wait(world.app.read(accountProvider.notifier).signOut());
      world.own('Yeni');
      final device = world.wait(world.store.device());
      String? sentAs;
      world.server.stalls = (device) {
        sentAs ??= device;
        return false;
      };
      world.enter(_ayse);

      expect((world.state as SignInDone).newAccount, isFalse);
      expect(world.states.whereType<SignInReading>(), isEmpty);
      expect(world.calls, isNot(contains('commitReplacement')));
      expect(world.linked, (account: _a, left: false));
      expect(world.account, (state: AccountState.on, email: _ayse));
      expect(world.held(_a), {'Kasa', 'Yeni'});
      // Nothing went out under the name a copied database would share.
      expect(sentAs, isNotNull);
      expect(sentAs, isNot(device));
    });

    scenario('also when the server refused a session still here', (world) {
      world
        ..open()
        ..link(_ayse);
      world.hook = (_) async => throw const SyncSignedOut();
      world.pass(30);
      expect(world.sync.phase, SyncPhase.signedOut);
      world.hook = null;
      world.enter(_ayse);
      expect(world.state, isA<SignInDone>());
      expect(world.sync.phase, SyncPhase.upToDate);
    });

    scenario('another account asks, and cancel keeps the link', (world) {
      world
        ..full(_bora)
        ..open()
        ..link(_ayse);
      world.wait(world.app.read(accountProvider.notifier).signOut());
      world.enter(_bora);
      expect(world.state, isA<SignInChoice>());
      world.wait(world.signIn.cancel());

      expect((world.state as SignInEmail).email, _bora);
      expect(world.auth.user, isNull);
      expect(world.linked, (account: _a, left: true));
      expect(world.here, {'Kasa'});
      expect(world.held(_a), {'Kasa'});
      expect(world.held(_b), {'Banka 1'});
      expect(world.backups, isEmpty);
    });
  });

  group('linked to one account, signing in to an empty one', () {
    /// "Kasa" is in the first account, and "Yeni" waits for it.
    void leaveFirst(_World world, {bool starters = false}) {
      if (starters) world.full(_bora, records: 0);
      world
        ..open()
        ..link(_ayse);
      world.wait(world.app.read(accountProvider.notifier).signOut());
      world
        ..own('Yeni')
        ..enter(_bora);
    }

    for (final starters in [false, true]) {
      final what = starters ? 'with the starter set' : 'without a set';
      scenario('$what: it asks, and nothing went there', (world) {
        leaveFirst(world, starters: starters);
        final choice = world.state as SignInChoice;
        expect((choice.device.records, choice.account.records), (2, 0));
        expect(choice.account.latest, isNull);
        expect(world.held(_b), isEmpty);
        world.closePage();
        expect(world.auth.user, isNull);
        expect(world.linked, (account: _a, left: true));
        expect(world.here, {'Kasa', 'Yeni'});
        expect(world.held(_b), isEmpty);
      });

      scenario('$what: the account stays, the device starts anew', (world) {
        leaveFirst(world, starters: starters);
        world.wait(world.signIn.choose(keepDevice: false));
        expect((world.state as SignInDone).newAccount, !starters);
        world.pass(60);
        world.expectWhole(_b);
        expect(world.here, isEmpty);
        expect(world.held(_a), {'Kasa'});
        expect(world.held(_b), isEmpty);
        expect(world.backups, {'kept_account'});
        expect(world.sync.phase, SyncPhase.upToDate);
        final cash = world.wait(world.db.select(world.db.accounts).get());
        // The account's own names if it has some, else the app's language.
        expect(cash.single.name, starters ? 'Nakit' : 'Cash');
      });

      scenario('$what: the device stays, as the user said', (world) {
        leaveFirst(world, starters: starters);
        world.wait(world.signIn.choose(keepDevice: true));
        expect(world.state, isA<SignInDone>());
        world.expectWhole(_b);
        expect(world.here, {'Kasa', 'Yeni'});
        expect(world.held(_a), {'Kasa'});
        expect(world.held(_b), {'Kasa', 'Yeni'});
      });
    }

    scenario('a break on the way keeps the choice', (world) {
      leaveFirst(world);
      world.server.offline = true;
      world.wait(world.signIn.choose(keepDevice: false));
      expect((world.state as SignInStopped).why, StopReason.offline);
      expect(world.linked.account, _a);
      expect(world.here, {'Kasa', 'Yeni'});
      world.server.offline = false;
      world.wait(world.signIn.retry());
      expect(world.state, isA<SignInDone>());
      world.expectWhole(_b);
      expect(world.here, isEmpty);
    });
  });

  group('a break', () {
    scenario('while reading: retry needs no new code', (world) {
      world
        ..full(_ayse)
        ..open()
        ..server.offline = true
        ..enter(_ayse);
      expect((world.state as SignInStopped).why, StopReason.offline);
      expect(world.auth.user?.id, _a);
      expect(world.linked.account, isNull);
      world.wait(world.signIn.retry());
      expect(world.state, isA<SignInStopped>());

      world.server.offline = false;
      world.calls.clear();
      world.wait(world.signIn.retry());
      expect(world.state, isA<SignInDone>());
      expect(world.calls, isNot(contains('verify')));
      expect(world.here, {'Banka 1'});
      world.expectWhole(_a);
    });

    scenario('that is not the connection says so', (world) {
      world
        ..open()
        ..hook = (call) async {
          if (call == 'pull') throw const SyncServerFailure();
        }
        ..enter(_ayse);
      expect((world.state as SignInStopped).why, StopReason.failed);
    });

    scenario('for an account of a newer app says so, at every try', (world) {
      world
        ..full(_ayse)
        ..open()
        ..hook = (call) async {
          if (call == 'pull') throw const SyncUpdateRequired();
        }
        ..enter(_ayse);
      expect((world.state as SignInStopped).why, StopReason.updateRequired);
      world.wait(world.signIn.retry());
      expect((world.state as SignInStopped).why, StopReason.updateRequired);
      expect(world.linked.account, isNull);
    });

    scenario('for more records than fit says so, and asks anew', (world) {
      world
        ..full(_ayse)
        ..open()
        ..own()
        ..enter(_ayse)
        ..hook = (call) async {
          if (call == 'addToReplacement') throw const SyncAccountFull();
        };
      world.wait(world.signIn.choose(keepDevice: true));
      expect((world.state as SignInStopped).why, StopReason.full);
      expect(world.held(_a), {'Banka 1'});

      // The same side would not fit the next time either.
      world.wait(world.signIn.retry());
      final choice = world.state as SignInChoice;
      expect((choice.busy, choice.failed), (false, false));
      world.wait(world.signIn.choose(keepDevice: false));
      expect(world.state, isA<SignInDone>());
      expect(world.here, {'Banka 1'});
    });

    group('knows of records in the account', () {
      void breakAt(_World world, String call, {int from = 1}) {
        var calls = 0;
        world.hook = (name) async {
          if (name == call && ++calls >= from) throw const SyncOffline();
        };
      }

      bool known(_World world) => (world.state as SignInStopped).hasRecords;

      scenario('not before one came', (world) {
        world
          ..full(_ayse)
          ..open();
        breakAt(world, 'pull');
        world.enter(_ayse);
        expect(known(world), isFalse);
      });

      scenario('once some came', (world) {
        world
          ..full(_ayse, records: 700)
          ..open();
        breakAt(world, 'pull', from: 2);
        world.enter(_ayse);
        expect(known(world), isTrue);
        // The next try gets none, which does not make them go away.
        world.wait(world.signIn.retry());
        expect(known(world), isTrue);
      });

      scenario('when it was compared', (world) {
        world
          ..full(_ayse)
          ..open()
          ..own()
          ..enter(_ayse);
        breakAt(world, 'startReplacement');
        world.wait(world.signIn.choose(keepDevice: true));
        expect(known(world), isTrue);
      });

      for (final starters in [false, true]) {
        scenario('not in a new one, starting set: $starters', (world) {
          if (starters) world.full(_ayse, records: 0);
          world
            ..open()
            ..own();
          breakAt(world, 'startReplacement');
          world.enter(_ayse);
          expect(known(world), isFalse);
        });
      }
    });

    scenario('while linking: retry keeps the side chosen', (world) {
      world
        ..full(_ayse)
        ..open()
        ..own()
        ..enter(_ayse)
        ..server.offline = true;
      world.wait(world.signIn.choose(keepDevice: true));
      expect((world.state as SignInStopped).why, StopReason.offline);
      expect(world.linked.account, isNull);

      world.server.offline = false;
      world.states.clear();
      world.wait(world.signIn.retry());
      expect(world.states.whereType<SignInChoice>().map((s) => s.busy), [true]);
      expect(world.state, isA<SignInDone>());
      expect(world.held(_a), {'Kasa'});
    });

    scenario('nothing was asked: retry asks if it has to by now', (world) {
      world
        ..open()
        ..own()
        ..hook = (call) async {
          if (call == 'startReplacement') throw const SyncOffline();
        }
        ..enter(_ayse);
      expect(world.state, isA<SignInStopped>());
      // Meanwhile another device fills the account.
      world.hook = null;
      world.full(_ayse);
      world.wait(world.signIn.retry());
      expect(world.state, isA<SignInChoice>());
      expect(world.held(_a), {'Banka 1'});
    });

    scenario('the account keeps changing: the user chooses again', (world) {
      world
        ..full(_ayse)
        ..open()
        ..own()
        ..enter(_ayse)
        ..hook = (call) async {
          if (call == 'commitReplacement') throw const AccountChanged();
        };
      world.wait(world.signIn.choose(keepDevice: true));
      final choice = world.state as SignInChoice;
      expect((choice.busy, choice.failed), (false, true));
      expect(world.held(_a), {'Banka 1'});
      expect(world.backups, isEmpty);

      world.hook = null;
      world.wait(world.signIn.choose(keepDevice: false));
      expect(world.state, isA<SignInDone>());
      expect(world.here, {'Banka 1'});
    });

    scenario('the session is gone by then: back to the address', (world) {
      world
        ..full(_ayse)
        ..open()
        ..server.offline = true
        ..enter(_ayse)
        ..server.offline = false;
      world.auth.become(null);
      world.wait(world.signIn.retry());
      final state = world.state as SignInEmail;
      expect((state.email, state.busy), (_ayse, false));
      expect(state.problem, isA<AuthFailed>());
      world.expectWhole(null);

      // And the way is open again.
      world.wait(world.signIn.sendCode(_ayse));
      world.wait(world.signIn.submit(_code));
      expect(world.state, isA<SignInDone>());
    });

    scenario('the server refuses the new session: nobody is in', (world) {
      world
        ..open()
        ..hook = (call) async {
          if (call == 'pull') throw const SyncSignedOut();
        }
        ..enter(_ayse);
      expect(world.state, isA<SignInEmail>());
      world.expectWhole(null);
    });

    scenario('linked, but what follows fails: it is done', (world) {
      world
        ..full(_ayse)
        ..open(onReset: () async => throw StateError('secret'))
        ..enter(_ayse);
      expect(world.state, isA<SignInDone>());
      world.expectWhole(_a);
    });
  });

  group('leaving', () {
    scenario('at the choice signs out', (world) {
      world
        ..full(_ayse)
        ..open()
        ..own()
        ..enter(_ayse)
        ..closePage();
      world.expectWhole(null);
      expect(world.here, {'Kasa'});
      expect(world.held(_a), {'Banka 1'});
    });

    scenario('while reading signs out before the answer', (world) {
      world
        ..full(_ayse)
        ..open();
      final release = Completer<void>();
      world.hook = (call) async {
        if (call == 'pull') await release.future;
      };
      world
        ..enter(_ayse)
        ..closePage();
      expect(world.auth.user, isNull);
      release.complete();
      world.pass(60);
      world.expectWhole(null);
      expect(world.here, isEmpty);
    });

    scenario('while the code is checked signs out after it', (world) {
      world
        ..full(_ayse)
        ..open();
      final release = Completer<void>();
      world.hook = (call) async {
        if (call == 'verify') await release.future;
      };
      world
        ..enter(_ayse)
        ..closePage();
      release.complete();
      world.pass(60);
      world.expectWhole(null);
      expect(world.calls, isNot(contains('pull')));
    });

    scenario('does not end the sign-in after it', (world) {
      world
        ..full(_ayse)
        ..open();
      final release = Completer<void>();
      var held = false;
      world.hook = (call) async {
        if (call != 'verify' || held) return;
        held = true;
        await release.future;
      };
      world
        ..enter(_ayse)
        ..closePage()
        ..enter(_ayse);
      expect((world.state as SignInCode).busy, isTrue);
      release.complete();
      world.pass(0);
      expect(world.state, isA<SignInDone>());
      world.expectWhole(_a);
    });

    scenario('after signing out never keeps the session', (world) {
      world
        ..open()
        ..link(_ayse);
      final account = world.app.read(accountProvider.notifier);
      // At every step behind the session, up to where it is done.
      var done = false;
      for (var hops = 0; !done; hops++) {
        world.wait(account.signOut());
        world.openPage();
        world.wait(world.signIn.sendCode(_ayse));
        var armed = true;
        final sessions = world.auth.watch().listen((user) {
          if (user == null || !armed) return;
          armed = false;
          void hop(int left) => left == 0
              ? unawaited(world.signIn.cancel())
              : scheduleMicrotask(() => hop(left - 1));
          hop(hops);
        });
        unawaited(world.signIn.submit(_code));
        world.pass(1);
        unawaited(sessions.cancel());
        done = world.state is SignInDone;
        final on = world.account.state == AccountState.on;
        expect(on, done, reason: 'after $hops');
        expect(world.auth.user != null, on, reason: 'after $hops');
        expect(world.linked, (account: _a, left: !on), reason: 'after $hops');
        world
          ..closePage()
          ..pass(60);
      }
    });

    scenario('with the code used, it is not asked for again', (world) {
      world
        ..open()
        ..openPage();
      world.wait(world.signIn.sendCode(_ayse));
      world.hook = (call) async {
        if (call == 'verify') unawaited(world.signIn.cancel());
      };
      unawaited(world.signIn.submit(_code));
      world.pass(1);
      world.hook = null;
      expect(world.auth.user, isNull);
      world.wait(world.signIn.sendCode(_ayse));
      expect(world.auth.sent, [_ayse, _ayse]);
    });

    scenario('with the code used, one sent elsewhere since stays', (world) {
      world
        ..open()
        ..openPage();
      world.wait(world.signIn.sendCode(_ayse));
      final release = Completer<void>();
      world.hook = (call) async {
        if (call == 'verify') await release.future;
      };
      unawaited(world.signIn.submit(_code));
      world.pass(1);
      unawaited(world.signIn.cancel());
      world.wait(world.signIn.sendCode(_bora));
      release.complete();
      world.pass(1);
      unawaited(world.signIn.cancel());
      world.pass(1);
      world.wait(world.signIn.sendCode(_bora));
      expect(world.state, isA<SignInCode>());
      expect(world.auth.sent, [_ayse, _bora]);
    });

    scenario('during a retry waits for no answer', (world) {
      world
        ..full(_ayse)
        ..open()
        ..server.offline = true
        ..enter(_ayse)
        ..server.offline = false;
      final release = Completer<void>();
      world.hook = (call) async {
        if (call == 'pull') await release.future;
      };
      unawaited(world.signIn.retry());
      world.pass(0);
      expect(world.state, isA<SignInReading>());
      world.wait(world.signIn.cancel());
      world.expectWhole(null);

      // The answer does nothing, and the next one waits for it.
      world.hook = null;
      world.wait(world.signIn.sendCode(_ayse));
      release.complete();
      world.pass(1);
      expect(world.state, isA<SignInCode>());
      world.expectWhole(null);
      expect(world.here, isEmpty);
    });

    scenario('done, cancel and closing change nothing', (world) {
      world
        ..open()
        ..enter(_ayse);
      world.wait(world.signIn.cancel());
      expect(world.state, isA<SignInDone>());
      world.closePage();
      world.expectWhole(_a);
    });

    scenario('before the device is linked, its records stay', (world) {
      world
        ..full(_ayse)
        ..open()
        ..own()
        ..enter(_ayse);
      world.hook = (call) async {
        if (call == 'addToReplacement') unawaited(world.signIn.cancel());
      };
      unawaited(world.signIn.choose(keepDevice: true));
      world.pass(0);
      expect(world.state, isA<SignInEmail>());
      world.expectWhole(null);
      expect(world.calls, isNot(contains('commitReplacement')));
      expect(world.held(_a), {'Banka 1'});
      expect(world.backups, isEmpty);
    });

    scenario('once the account is being replaced, it is done', (world) {
      world
        ..full(_ayse)
        ..open()
        ..own()
        ..enter(_ayse);
      Future<void>? cancelled;
      world.hook = (call) async {
        if (call == 'commitReplacement') cancelled ??= world.signIn.cancel();
      };
      unawaited(world.signIn.choose(keepDevice: true));
      world.pass(0);
      world.wait(cancelled!);
      expect(world.state, isA<SignInDone>());
      world.expectWhole(_a);
      expect(world.held(_a), {'Kasa'});
      expect(world.backups, {'kept_device'});
    });

    scenario('once the records are being replaced, it is done', (world) {
      world
        ..full(_ayse)
        ..open()
        ..own()
        ..enter(_ayse);
      Future<void>? cancelled;
      // The backup, inside the transaction that links.
      world.onClock = () => cancelled ??= world.signIn.cancel();
      unawaited(world.signIn.choose(keepDevice: false));
      world.pass(0);
      world.wait(cancelled!);
      expect(world.state, isA<SignInDone>());
      world.expectWhole(_a);
      expect(world.here, {'Banka 1'});
      expect(world.backups, {'kept_account'});
    });

    scenario('during a last step that fails, it is left', (world) {
      world
        ..full(_ayse)
        ..open()
        ..own()
        ..enter(_ayse);
      Future<void>? cancelled;
      world.hook = (call) async {
        if (call != 'commitReplacement') return;
        cancelled ??= world.signIn.cancel();
        throw const SyncOffline();
      };
      unawaited(world.signIn.choose(keepDevice: true));
      world.pass(0);
      world.wait(cancelled!);
      expect(world.state, isA<SignInEmail>());
      world.expectWhole(null);
      expect(world.held(_a), {'Banka 1'});
      expect(world.here, {'Kasa'});
    });

    // The page is closed at each call in turn, before it or after its answer.
    // Whatever that hits, the device is in the account with a session, or in
    // neither with its records as they were.
    for (final keepDevice in [true, false]) {
      test('at any moment is clean, keepDevice: $keepDevice', () {
        for (var at = 0, ended = false; !ended; at++) {
          fakeAsync((async) {
            final world = _World(async)
              ..full(_ayse)
              ..open()
              ..own()
              ..openPage();
            world.wait(world.signIn.sendCode(_ayse));
            var moment = 0;
            var closed = false;
            Future<void> count(String _) async {
              if (moment++ == at) {
                closed = true;
                world._page!.close();
              }
              // Lets the closing go as far as it can by itself.
              await Future<void>.delayed(Duration.zero);
            }

            world.hook = count;
            world.server.after = count;
            unawaited(world.signIn.submit(_code));
            world.pass(1);
            if (!closed) {
              unawaited(world.signIn.choose(keepDevice: keepDevice));
              world.pass(1);
            }
            ended = !closed;
            world.hook = null;
            world.server.after = null;
            world.closePage();
            world.pass(60);

            final reason = 'closed at $at';
            final linked = world.linked.account;
            world.expectWhole(linked, reason: reason);
            if (linked == null) {
              expect(world.here, {'Kasa'}, reason: reason);
              expect(world.held(_a), {'Banka 1'}, reason: reason);
            } else {
              expect(world.held(_a), world.here, reason: reason);
            }
            world.close();
          });
        }
      });
    }
  });

  // The same for a device in one account and a new, empty other one.
  for (final keepDevice in [true, false]) {
    test('leaving at any moment keeps two accounts apart, '
        'keepDevice: $keepDevice', () {
      final ends = <String?>{};
      for (var at = 0, ended = false; !ended; at++) {
        fakeAsync((async) {
          final world = _World(async)
            ..open()
            ..link(_ayse);
          world.wait(world.app.read(accountProvider.notifier).signOut());
          world
            ..own('Yeni')
            ..openPage();
          world.wait(world.signIn.sendCode(_bora));
          var moment = 0;
          var closed = false;
          Future<void> count(String _) async {
            if (moment++ == at) {
              closed = true;
              world._page!.close();
            }
            await Future<void>.delayed(Duration.zero);
          }

          world.hook = count;
          world.server.after = count;
          unawaited(world.signIn.submit(_code));
          world.pass(1);
          if (!closed) {
            unawaited(world.signIn.choose(keepDevice: keepDevice));
            world.pass(1);
          }
          ended = !closed;
          world.hook = null;
          world.server.after = null;
          world.closePage();
          world.pass(60);

          final reason = 'closed at $at';
          final linked = world.linked.account;
          ends.add(linked);
          expect(world.held(_a), {'Kasa'}, reason: reason);
          if (linked == _a) {
            expect(world.auth.user, isNull, reason: reason);
            expect(world.here, {'Kasa', 'Yeni'}, reason: reason);
            expect(world.held(_b), isEmpty, reason: reason);
            expect(world.backups, isEmpty, reason: reason);
            expect(world.wait(world.store.waiting()), hasLength(1));
          } else {
            world.expectWhole(_b, reason: reason);
            final kept = keepDevice ? {'Kasa', 'Yeni'} : <String>{};
            expect(world.here, kept, reason: reason);
            expect(world.held(_b), kept, reason: reason);
          }
          world.close();
        });
      }
      expect(ends, {_a, _b});
    });
  }

  group('another tab', () {
    scenario('links the same account while the choice is open', (world) {
      world
        ..full(_ayse)
        ..open()
        ..own()
        ..enter(_ayse);
      world.wait(world.store.link(_a));
      world.pass(0);
      world.wait(world.signIn.cancel());
      // It is that tab's by now.
      world.expectWhole(_a);
    });

    scenario('signs in to another account while the choice is open', (world) {
      world
        ..full(_ayse)
        ..full(_bora)
        ..open()
        ..own()
        ..enter(_ayse);
      world.auth.become(_user(_bora));
      world.wait(world.signIn.choose(keepDevice: true));
      expect((world.state as SignInEmail).email, _ayse);
      // That session is not this page's to end.
      expect(world.auth.user?.id, _b);
      expect(world.linked.account, isNull);
      expect(world.held(_a), {'Banka 1'});
      expect(world.held(_b), {'Banka 1'});
      expect(world.here, {'Kasa'});
    });

    scenario('signs in to another account before a retry', (world) {
      world
        ..full(_ayse)
        ..full(_bora)
        ..open()
        ..server.offline = true
        ..enter(_ayse)
        ..server.offline = false
        ..calls.clear();
      world.auth.become(_user(_bora));
      world.wait(world.signIn.retry());
      expect(world.state, isA<SignInEmail>());
      // Nothing of the other account was read for this page.
      expect(world.calls, isEmpty);
      expect(world.auth.user?.id, _b);
      expect(world.here, isEmpty);
    });

    scenario('signs in to another account just before the reading', (world) {
      world
        ..full(_ayse)
        ..full(_bora, records: 2)
        ..open()
        ..own()
        ..openPage();
      world.wait(world.signIn.sendCode(_ayse));
      world.states.clear();
      // The first state after the code comes right before the request.
      final page = world.app.listen(signInProvider, (_, state) {
        if (state is SignInReading && state.total == null) {
          world.auth.become(_user(_bora));
        }
      });
      world.wait(world.signIn.submit(_code));
      page.close();
      expect(world.states.whereType<SignInChoice>(), isEmpty);
      expect(world.state, isA<SignInEmail>());
      expect(world.auth.user?.id, _b);
      expect(world.linked.account, isNull);
      expect(world.here, {'Kasa'});
    });

    scenario('was in the account already: cancelling leaves it there', (world) {
      world
        ..open()
        ..link(_ayse)
        ..openPage();
      world.wait(world.signIn.sendCode(_ayse));
      world.hook = (call) async {
        if (call == 'verify') unawaited(world.signIn.cancel());
      };
      unawaited(world.signIn.submit(_code));
      world.pass(0);
      world.expectWhole(_a);
      expect(world.state, isA<SignInEmail>());
    });
  });

  group('signing out', () {
    scenario('keeps the records and the link, and is no alarm', (world) {
      world
        ..open()
        ..link(_ayse)
        ..auth.offline = true
        ..server.offline = true;
      world.wait(world.app.read(accountProvider.notifier).signOut());
      expect(world.account, (state: AccountState.off, email: null));
      expect(world.linked, (account: _a, left: true));
      expect(world.auth.user, isNull);
      world.own('Yeni');
      world.pass(60);
      expect(world.here, {'Kasa', 'Yeni'});
      expect(world.wait(world.store.waiting()), isNotEmpty);
      expect(world.calls, ['signOut']);
    });
  });

  group('an undone wipe while signed out', () {
    /// "Kasa" is in the account, and "Yeni" waits for it. [ended] is a session
    /// that ended by itself. Returns what undoes the wipe.
    Future<void> Function() wipe(_World world, {bool ended = false}) {
      world
        ..open()
        ..link(_ayse);
      if (ended) {
        world.auth.become(null);
        world.pass(0);
      } else {
        world.wait(world.app.read(accountProvider.notifier).signOut());
      }
      world.own('Yeni');
      final undo = world.wait(
        world.app
            .read(dataReplacementProvider.notifier)
            .run(
              DataChange.wipe,
              (backup) => backup.wipe(language: 'en'),
              told: DataReach.leaving,
            ),
      )!;
      expect(world.here, isEmpty);
      expect(world.linked, (account: null, left: false));
      return undo;
    }

    /// All that sync knows of this device.
    List<Object> notes(_World world) => [
      ...world.wait(world.db.select(world.db.syncState).get()),
      ...world.wait(world.db.select(world.db.syncEntries).get()),
    ];

    for (final ended in [false, true]) {
      scenario('the same account goes on, ended: $ended', (world) {
        final undo = wipe(world, ended: ended);
        world.wait(undo());
        expect(world.here, {'Kasa', 'Yeni'});
        expect(world.linked, (account: _a, left: !ended));
        expect(
          world.account.state,
          ended ? AccountState.ended : AccountState.off,
        );
        expect(world.wait(world.store.waiting()), hasLength(1));

        world.states.clear();
        world.enter(_ayse);
        expect(world.states.whereType<SignInChoice>(), isEmpty);
        expect(world.state, isA<SignInDone>());
        world.expectWhole(_a);
        expect(world.held(_a), {'Kasa', 'Yeni'});
        expect(world.backups, isEmpty);
        expect(world.sync.phase, SyncPhase.upToDate);
      });
    }

    scenario('another account asks first', (world) {
      final undo = wipe(world);
      world.wait(undo());
      world.enter(_bora);
      expect(world.state, isA<SignInChoice>());
      expect(world.held(_b), isEmpty);
      world.wait(world.signIn.cancel());
      expect(world.linked, (account: _a, left: true));
      expect(world.held(_b), isEmpty);
    });

    scenario('all notes are as before, and the count goes on', (world) {
      world
        ..open()
        ..link(_ayse);
      world.wait(world.app.read(accountProvider.notifier).signOut());
      world.own('Yeni');
      final before = notes(world);
      final undo = world.wait(
        world.app
            .read(dataReplacementProvider.notifier)
            .run(
              DataChange.wipe,
              (backup) => backup.wipe(language: 'en'),
              told: DataReach.leaving,
            ),
      )!;
      expect(notes(world), isEmpty);
      world.wait(undo());
      expect(notes(world), unorderedEquals(before));

      final last = world.wait(world.store.waiting()).single.version;
      world.own('Sonra');
      expect([
        for (final e in world.wait(world.store.waiting())) e.version,
      ], unorderedEquals([last, last + 1]));
    });

    scenario('linked by another tab since: nothing is touched', (world) {
      final undo = wipe(world);
      world.wait(world.store.link(_b));
      final before = notes(world);
      expect(() => world.wait(undo()), throwsA(isA<DataReachChanged>()));
      expect(world.here, isEmpty);
      expect(world.linked, (account: _b, left: false));
      expect(notes(world), before);
    });
  });

  group('deleting the account', () {
    AccountNotifier notifier(_World world) =>
        world.app.read(accountProvider.notifier);

    scenario('leaves the records here and nothing else', (world) {
      world
        ..open()
        ..link(_ayse);
      world.wait(notifier(world).deleteAccount());
      expect(world.account, (state: AccountState.off, email: null));
      world.expectWhole(null);
      expect(world.linked.left, isFalse);
      expect(world.here, {'Kasa'});
      expect(world.calls.take(2), ['deleteAccount', 'signOut']);
      expect(() => world.held(_a), throwsA(isA<SyncSignedOut>()));
    });

    scenario('offline changes nothing', (world) {
      world
        ..open()
        ..link(_ayse)
        ..server.offline = true;
      expect(
        () => world.wait(notifier(world).deleteAccount()),
        throwsA(isA<SyncOffline>()),
      );
      world.expectWhole(_a);
      expect(world.account.state, AccountState.on);
      world.server.offline = false;
      expect(world.held(_a), {'Kasa'});
    });

    scenario('with only the reply lost goes on as deleted', (world) {
      world
        ..open()
        ..link(_ayse);
      world.server.after = (call) async {
        if (call == 'deleteAccount') throw const SyncOffline();
      };
      world.wait(notifier(world).deleteAccount());
      world.expectWhole(null);
      expect(world.account.state, AccountState.off);
      expect(world.here, {'Kasa'});
      expect(world.calls.where((c) => c == 'deleteAccount'), hasLength(2));
    });

    scenario('that never arrived is asked for again', (world) {
      world
        ..open()
        ..link(_ayse);
      var lost = false;
      world.hook = (call) async {
        if (call != 'deleteAccount' || lost) return;
        lost = true;
        throw const SyncOffline();
      };
      world.wait(notifier(world).deleteAccount());
      world.expectWhole(null);
      expect(() => world.held(_a), throwsA(isA<SyncSignedOut>()));
    });

    for (final other in [null, _bora]) {
      scenario('lost, then the session is $other: not taken as deleted', (
        world,
      ) {
        world
          ..open()
          ..link(_ayse);
        world.hook = (call) async {
          if (call != 'deleteAccount') return;
          world.auth.become(other == null ? null : _user(other));
          throw const SyncOffline();
        };
        expect(
          () => world.wait(notifier(world).deleteAccount()),
          throwsA(isA<SyncSignedOut>()),
        );
        expect(world.linked.account, _a);
        expect(world.auth.user?.email, other);
        expect(world.held(_a), {'Kasa'});
      });
    }

    scenario('never deletes who else is signed in', (world) {
      world
        ..full(_bora)
        ..open()
        ..link(_ayse);
      world.auth.become(_user(_bora));
      expect(
        () => world.wait(notifier(world).deleteAccount()),
        throwsA(isA<SyncSignedOut>()),
      );
      expect(world.held(_a), {'Kasa'});
      expect(world.held(_b), {'Banka 1'});
    });

    scenario('signs out though the link cannot be removed', (world) {
      world
        ..open()
        ..link(_ayse);
      world.wait(
        world.db.customStatement(
          'CREATE TEMP TRIGGER stuck BEFORE DELETE ON sync_state '
          "WHEN OLD.key = 'account' BEGIN SELECT RAISE(ABORT, 'no'); END",
        ),
      );
      world.wait(notifier(world).deleteAccount());
      expect(world.auth.user, isNull);
      expect(world.account.state, AccountState.ended);
    });

    scenario('unlinks though signing out fails', (world) {
      world
        ..open()
        ..link(_ayse)
        ..hook = (call) async {
          if (call == 'signOut') throw const AuthFailed();
        };
      world.wait(notifier(world).deleteAccount());
      expect(world.linked.account, isNull);
      expect(world.account.state, AccountState.off);
    });

    scenario('goes on when the app has let go of it', (world) {
      world
        ..open()
        ..link(_ayse);
      final release = Completer<void>();
      world.server.after = (call) async {
        if (call == 'deleteAccount') await release.future;
      };
      final deleting = notifier(world).deleteAccount();
      world.pass(0);
      world.app.dispose();
      release.complete();
      world.wait(deleting);
      world.expectWhole(null);
    });
  });
}
