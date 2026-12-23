import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/app/sync_service.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/data/repos/recurring_repo.dart';
import 'package:melfi/data/sync/sync_server.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/domain/recurrence.dart';
import 'package:melfi/features/recurring/recurring_model.dart';
import 'package:melfi/features/wallet/wallet_view.dart';

import '../support/devices.dart';
import '../support/fake_sync_server.dart';

final _start = DateTime(2026, 12, 22, 9);

/// A device with the app's providers around it, all inside [async].
class _World {
  _World(this.async) {
    server = FakeSyncServer(clock: () => _start.add(async.elapsed));
    device = Device(server);
    server.before = (call) async {
      if (device.offline) return;
      calls.add((call, async.elapsed.inSeconds));
      await hook?.call(call);
    };
  }

  final FakeAsync async;
  late final FakeSyncServer server;
  late final Device device;

  /// What reached the server, and after how many seconds.
  final calls = <(String, int)>[];
  Future<void> Function(String call)? hook;
  final containers = <ProviderContainer>[];

  /// When each run asked the server: every run here pulls once.
  List<int> get runs => [
    for (final (call, at) in calls)
      if (call == 'pull') at,
  ];

  ProviderContainer container() {
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(device.db),
        syncServerProvider.overrideWithValue(device.session),
      ],
    );
    containers.add(container);
    return container;
  }

  /// Links the device and forgets the calls that took.
  void link() {
    wait(uploadAll(device));
    calls.clear();
  }

  /// The app with its sync service, as `MelfiApp` keeps it alive.
  ProviderContainer start() {
    final app = container()..listen(syncServiceProvider, (_, _) {});
    pass(0);
    return app;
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
    async.elapse(Duration(seconds: seconds));
    async.flushMicrotasks();
  }

  /// A change of the user's to something that syncs.
  void change([String value = '80']) =>
      wait(device.db.setSetting('budget_warn_percent', value));

  void lifecycle(List<AppLifecycleState> states) {
    for (final state in states) {
      TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(state);
    }
    pass(0);
  }

  void hide() =>
      lifecycle([AppLifecycleState.inactive, AppLifecycleState.hidden]);

  void show() =>
      lifecycle([AppLifecycleState.inactive, AppLifecycleState.resumed]);

  void close() {
    for (final container in containers) {
      container.dispose();
    }
    wait(device.db.close());
  }
}

SyncStatus _status(ProviderContainer app) => app.read(syncServiceProvider);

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

  group('off', () {
    test('without a server nothing is touched', () {
      fakeAsync((async) {
        final app = ProviderContainer(
          overrides: [
            databaseProvider.overrideWith((ref) => throw StateError('touched')),
          ],
        );
        app.listen(syncServiceProvider, (_, _) {});
        unawaited(app.read(syncServiceProvider.notifier).syncNow());
        async.elapse(const Duration(hours: 1));

        expect(app.read(syncServiceProvider).phase, SyncPhase.off);
        expect(app.read(syncEngineProvider), isNull);
        expect(async.pendingTimers, isEmpty);
        app.dispose();
      });
    });

    scenario('without an account there is no call and no timer', (world) {
      final app = world.start();
      unawaited(app.read(syncServiceProvider.notifier).syncNow());
      world.change();
      world.pass(3600);

      expect(_status(app).phase, SyncPhase.off);
      expect(world.calls, isEmpty);
      expect(world.async.pendingTimers, isEmpty);
    });

    scenario('without an account the app generates at once', (world) {
      final app = world.container();
      var written = -1;
      unawaited(app.read(generationProvider.future).then((n) => written = n));
      world.async.flushMicrotasks();

      expect(written, 0);
      expect(world.calls, isEmpty);
    });
  });

  group('when it runs', () {
    scenario('at launch and then every 30 seconds', (world) {
      world.link();
      world.start();
      world.pass(95);
      expect(world.runs, [0, 30, 60, 90]);
    });

    scenario('2 seconds after the last local change', (world) {
      world.link();
      world.start();
      world.pass(10);
      world.change('80');
      world.pass(1);
      world.change('100');
      world.pass(1);
      expect(world.runs, [0]);
      world.pass(1);
      expect(world.runs, [0, 13]);
      // The next one counts from there.
      world.pass(30);
      expect(world.runs, [0, 13, 43]);
    });

    scenario('again for a change made during a run', (world) {
      world.link();
      final release = Completer<void>();
      world.hook = (call) async {
        if (call == 'pull') await release.future;
      };
      world.start();
      world.change();
      world.pass(5);
      expect(world.runs, [0]);
      world.hook = null;
      release.complete();
      world.pass(0);

      // The run under way had passed its push, so another one follows.
      expect(world.calls.map((c) => c.$1), contains('push'));
      expect(world.runs, [0, 5]);
      expect(_status(world.containers.single).waiting, 0);
    });

    scenario('not in the background, and at once on resume', (world) {
      world.link();
      world.start();
      world.hide();
      world.change();
      world.pass(3600);
      expect(world.runs, [0]);

      world.show();
      expect(world.runs, [0, 3600]);
      world.pass(30);
      expect(world.runs, [0, 3600, 3630]);
    });

    scenario('a change just before hiding goes at once, and once', (world) {
      world.link();
      world.start();
      world.pass(10);
      world.change();
      world.hide();
      expect(world.runs, [0, 10]);
      expect(world.calls, contains(('push', 10)));
      expect(world.wait(world.device.store.waiting()), isEmpty);
      expect(world.async.pendingTimers, isEmpty);

      world.change('100');
      world.pass(3600);
      expect(world.runs, [0, 10]);
    });

    scenario('hidden during a run, what it left goes after it', (world) {
      world.link();
      final release = Completer<void>();
      world.hook = (_) => release.future;
      world.start();
      world.change();
      world.hide();
      expect(world.runs, [0]);
      world.hook = null;
      world.pass(5);
      release.complete();
      world.pass(3600);

      expect(world.runs, [0, 5]);
      expect(world.wait(world.device.store.waiting()), isEmpty);
    });

    scenario('a failure while hidden is not shown nor repeated', (world) {
      world.link();
      final app = world.start();
      world.change();
      world.server.offline = true;
      world.calls.clear();
      world.hide();
      world.pass(3600);
      // Each run stops at its first call.
      expect(world.calls, [('push', 0)]);
      expect(_status(app).phase, SyncPhase.waiting);

      world.show();
      expect(world.calls, [('push', 0), ('push', 3600)]);
      expect(_status(app).phase, SyncPhase.offline);
      world.pass(5);
      expect(world.calls.last, ('push', 3605));
    });

    scenario('back before the hidden run fails, it runs again', (world) {
      world.link();
      final app = world.start();
      final release = Completer<void>();
      world.hook = (_) async {
        await release.future;
        throw const SyncOffline();
      };
      world.change();
      world.hide();
      world.show();
      world.hook = null;
      world.pass(20);
      release.complete();
      world.pass(0);

      expect(world.runs.last, 20);
      expect(_status(app).phase, SyncPhase.upToDate);
    });

    scenario('nothing goes on hiding when the user has to act', (world) {
      world.link();
      world.hook = (_) async => throw const SyncSignedOut();
      final app = world.start();
      world.change();
      final calls = world.calls.length;
      world.hide();
      world.pass(60);
      expect(world.calls, hasLength(calls));
      expect(_status(app).phase, SyncPhase.signedOut);
    });

    scenario('starts and stops with the account', (world) {
      final app = world.start();
      expect(world.calls, isEmpty);

      world.link();
      world.pass(30);
      expect(_status(app).phase, SyncPhase.upToDate);
      expect(world.runs, isNotEmpty);

      world.wait(world.device.store.unlink());
      world.calls.clear();
      world.change('100');
      world.pass(3600);
      expect(_status(app).phase, SyncPhase.off);
      expect(_status(app).lastSync, isNull);
      expect(world.calls, isEmpty);
      expect(world.async.pendingTimers, isEmpty);
    });

    scenario('a run that ends after the unlinking changes no status', (world) {
      world.link();
      final release = Completer<void>();
      world.hook = (_) async {
        await release.future;
        throw const SyncSignedOut();
      };
      final app = world.start();
      world.wait(world.device.store.unlink());
      release.complete();
      world.pass(3600);

      expect(_status(app).phase, SyncPhase.off);
      expect(world.runs, [0]);
    });

    scenario('another account linked during a run gets its own', (world) {
      final owner = Device(world.server)..user = 'another';
      world
        ..wait(owner.switcher.link('another', keepDevice: true))
        ..wait(owner.db.close())
        ..link();
      final release = Completer<void>();
      world.hook = (_) => release.future;
      final app = world.start();
      // As another tab does: it signs in, then links.
      world.device.user = 'another';
      world.wait(world.device.store.link('another'));
      world.hook = null;
      release.complete();
      world.pass(0);

      // The run for the old account says nothing about this one.
      expect(world.runs, [0, 0]);
      expect(_status(app).phase, SyncPhase.upToDate);
    });

    scenario('disposing cancels every timer', (world) {
      world.link();
      final app = world.start();
      world.change();
      app.dispose();
      world.pass(0);
      expect(world.async.pendingTimers, isEmpty);
    });
  });

  group('after a failure', () {
    scenario('the pauses grow to 300 seconds', (world) {
      world.link();
      world.server.offline = true;
      final app = world.start();
      world.pass(800);
      expect(world.runs, [0, 5, 20, 65, 200, 500, 800]);
      expect(_status(app).phase, SyncPhase.offline);

      world.server.offline = false;
      world.pass(300);
      expect(_status(app).phase, SyncPhase.upToDate);
      // Back to 30 seconds.
      world.pass(30);
      expect(world.runs.sublist(7), [1100, 1130]);
    });

    scenario('a local change does not shorten them', (world) {
      world.link();
      world.server.offline = true;
      final app = world.start();
      world.pass(1);
      world.change();
      world.pass(3);
      expect(world.calls, hasLength(1));
      expect(_status(app).phase, SyncPhase.offline);
      expect(_status(app).waiting, 1);
      world.pass(1);
      expect(world.calls.map((c) => c.$2), [0, 5]);
    });

    scenario('syncNow and resume do', (world) {
      world.link();
      world.server.offline = true;
      final app = world.start();
      world.pass(21);
      expect(world.runs, [0, 5, 20]);

      world.wait(app.read(syncServiceProvider.notifier).syncNow());
      expect(world.runs, [0, 5, 20, 21]);
      world.pass(5);
      expect(world.runs, [0, 5, 20, 21, 26]);

      world.hide();
      world.pass(1);
      world.show();
      expect(world.runs, [0, 5, 20, 21, 26, 27]);
    });

    for (final (error, phase) in <(Object, SyncPhase)>[
      (const SyncOffline(), SyncPhase.offline),
      (const SyncAccountFull(), SyncPhase.full),
      (const SyncServerFailure(), SyncPhase.failed),
      (StateError('secret'), SyncPhase.failed),
    ]) {
      scenario('$phase for ${error.runtimeType}, and it goes on', (world) {
        world.link();
        world.hook = (_) async => throw error;
        final app = world.start();
        expect(_status(app).phase, phase);
        world.pass(5);
        expect(world.runs, [0, 5]);

        world.hook = null;
        world.pass(15);
        expect(_status(app).phase, SyncPhase.upToDate);
      });
    }

    for (final (error, phase) in <(SyncException, SyncPhase)>[
      (const SyncSignedOut(), SyncPhase.signedOut),
      (const SyncUpdateRequired(), SyncPhase.updateRequired),
    ]) {
      scenario('$phase stops the timer', (world) {
        world.link();
        world.hook = (_) async => throw error;
        final app = world.start();
        world.change();
        world.pass(3600);
        expect(world.calls, hasLength(1));
        expect(_status(app).phase, phase);
        expect(_status(app).waiting, 1);

        world.hook = null;
        world.wait(app.read(syncServiceProvider.notifier).syncNow());
        expect(_status(app).phase, SyncPhase.upToDate);
      });
    }
  });

  group('status', () {
    scenario('what waits is live', (world) {
      world.link();
      final app = world.start();
      expect(_status(app).phase, SyncPhase.upToDate);

      world.change();
      expect(_status(app).phase, SyncPhase.waiting);
      expect(_status(app).waiting, 1);

      world.pass(2);
      expect(_status(app).phase, SyncPhase.upToDate);
      expect(_status(app).waiting, 0);
    });

    scenario('the last sync survives a restart', (world) {
      world.link();
      world.device.now = DateTime(2026, 12, 22, 10);
      final first = world.start();
      expect(_status(first).lastSync, DateTime(2026, 12, 22, 10));
      first.dispose();

      world.server.offline = true;
      final second = world.start();
      expect(_status(second).phase, SyncPhase.offline);
      expect(_status(second).lastSync, DateTime(2026, 12, 22, 10));
    });
  });

  group('after records changed', () {
    /// Another device of the account, which has sent a new budget warning.
    Device other(_World world) {
      final device = Device(world.server);
      world.wait(device.store.link(syncUser));
      world.wait(device.engine.run());
      world.wait(device.db.setSetting('budget_warn_percent', '80'));
      world.wait(device.engine.run());
      world.calls.clear();
      return device;
    }

    scenario('the preferences are read and the view stays', (world) {
      world.link();
      final theirs = other(world);
      final app = world.container();
      app.read(walletViewProvider.notifier).select('card');
      app.listen(syncServiceProvider, (_, _) {});
      world.pass(0);

      expect(app.read(prefsProvider).budgetWarn, 80);
      expect(app.read(walletViewProvider).selectedCardId, 'card');
      world.wait(theirs.db.close());
    });

    scenario('also when the run failed after writing them', (world) {
      world.link();
      final theirs = other(world);
      // Too large for the account: the run ends as full, after its pull.
      world.wait(world.device.db.setSetting('card_order', 'x' * 40000));
      final app = world.start();

      expect(_status(app).phase, SyncPhase.full);
      expect(app.read(prefsProvider).budgetWarn, 80);
      world.wait(theirs.db.close());
    });

    scenario('also when the pull at launch brought them', (world) {
      world.link();
      final theirs = other(world);
      final app = world.container();
      world.wait(app.read(generationProvider.future));
      expect(app.read(prefsProvider).budgetWarn, 90);

      app.listen(syncServiceProvider, (_, _) {});
      world.pass(0);
      expect(app.read(prefsProvider).budgetWarn, 80);
      world.wait(theirs.db.close());
    });

    scenario('a replacement forgets the view, and nothing hangs', (world) {
      world.link();
      final theirs = other(world);
      final app = world.container()
        ..listen(generationProvider, (_, _) {})
        ..listen(syncServiceProvider, (_, _) {});
      world.pass(5);
      app.read(walletViewProvider.notifier).select('card');
      world.wait(uploadAll(theirs));
      world.pass(30);

      final backups = world.wait(
        world.device.db.select(world.device.db.autoBackups).get(),
      );
      expect(backups.map((b) => b.reason), ['account_replaced']);
      expect(app.read(walletViewProvider).selectedCardId, isNull);
      expect(app.read(generationProvider).hasValue, isTrue);
      expect(app.read(generationProvider).isLoading, isFalse);
      expect(_status(app).phase, SyncPhase.upToDate);
      world.wait(theirs.db.close());
    });

    scenario('generating again settles', (world) {
      world.link();
      final theirs = other(world);
      final category = world
          .wait(
            (theirs.db.select(
              theirs.db.categories,
            )..where((c) => c.kind.equals('expense'))).get(),
          )
          .first
          .id;
      // A rule with a date that only this device has reached.
      world.wait(
        theirs.rules.add(
          RuleDraft(
            kind: 'expense',
            name: 'Kira',
            amountKurus: 900000,
            isVariable: false,
            schedule: Schedule(
              frequency: Frequency.monthly,
              dayOfMonth: 23,
              startDate: _start,
            ),
            autoPost: true,
            payment: PaymentRef(PaymentKind.account, cashAccountId),
            categoryId: category,
          ),
        ),
      );
      world.wait(theirs.engine.run());
      world.calls.clear();
      world.device.now = DateTime(2026, 12, 23, 9);
      final app = world.container()
        ..listen(generationProvider, (_, _) {})
        ..listen(syncServiceProvider, (_, _) {});
      world.pass(10);

      final written = world.wait(
        world.device.db.select(world.device.db.movements).get(),
      );
      expect(written, hasLength(1));
      expect(_status(app).phase, SyncPhase.upToDate);
      expect(_status(app).waiting, 0);

      world.calls.clear();
      world.pass(300);
      expect(
        world.calls,
        everyElement(predicate<(String, int)>((call) => call.$1 == 'pull')),
      );
      expect(world.runs, hasLength(10));
      for (var i = 1; i < world.runs.length; i++) {
        expect(world.runs[i] - world.runs[i - 1], 30);
      }
      world.wait(theirs.db.close());
    });
  });

  group('an undo on screen', () {
    /// Another device of the account.
    Device other(_World world) {
      final device = Device(world.server);
      world.wait(device.store.link(syncUser));
      world.wait(device.engine.run());
      return device;
    }

    void send(_World world, Device from, String value) {
      world.wait(from.db.setSetting('budget_warn_percent', value));
      world.wait(from.engine.run());
      world.calls.clear();
    }

    void show(ProviderContainer app, {bool undo = true}) => app
        .read(toastProvider.notifier)
        .show('Silindi', onUndo: undo ? () {} : null);

    scenario('goes when a change of another device arrives', (world) {
      world.link();
      final theirs = other(world);
      final app = world.start();
      world.pass(27);
      send(world, theirs, '80');
      show(app);
      world.pass(2);
      expect(app.read(toastProvider), isNotNull);
      world.pass(1);
      expect(world.runs, isNotEmpty);
      expect(app.read(toastProvider), isNull);

      // One that offers nothing says what it has to say.
      send(world, theirs, '100');
      world.pass(28);
      show(app, undo: false);
      world.pass(2);
      expect(app.read(prefsProvider).budgetWarn, 100);
      expect(app.read(toastProvider), isNotNull);
      world.wait(theirs.db.close());
    });

    scenario('stays while the change it is about is sent', (world) {
      world.link();
      final app = world.start();
      world.calls.clear();
      world.change();
      show(app);
      world.pass(3);
      expect(world.calls.map((c) => c.$1), containsAll(['push', 'pull']));
      expect(_status(app).waiting, 0);
      expect(app.read(toastProvider)?.onUndo, isNotNull);
    });

    scenario('does not wait for the rest of the run', (world) {
      world.link();
      final theirs = other(world);
      final app = world.start();
      world.pass(28);
      send(world, theirs, '80');
      show(app);
      final answer = Completer<void>();
      world.hook = (call) async {
        // Typed during the pull, so it is sent after it.
        if (call == 'pull') await world.device.db.setSetting('card_sort', 'x');
        if (call == 'push') await answer.future;
      };
      world.pass(2);
      expect(world.calls.map((c) => c.$1), ['pull', 'push']);
      expect(app.read(toastProvider), isNull);
      answer.complete();
      world.pass(0);
      world.wait(theirs.db.close());
    });

    scenario('goes when another set takes the place of all records', (world) {
      world.link();
      final theirs = other(world);
      final app = world.start();
      world.pass(28);
      world.wait(uploadAll(theirs));
      show(app);
      world.pass(2);
      expect(app.read(toastProvider), isNull);
      world.wait(theirs.db.close());
    });
  });

  group('generation', () {
    scenario('waits for the pull, 3 seconds at most', (world) {
      world.link();
      final release = Completer<void>();
      world.hook = (_) => release.future;
      final app = world.container();
      var written = -1;
      unawaited(app.read(generationProvider.future).then((n) => written = n));
      world.pass(2);
      expect(written, -1);
      world.pass(1);
      expect(written, 0);
      release.complete();
      world.pass(0);
    });

    scenario('goes on when the pull fails', (world) {
      world.link();
      world.server.offline = true;
      final app = world.container();
      expect(world.wait(app.read(generationProvider.future)), 0);
      expect(world.runs, [0]);
    });
  });
}
