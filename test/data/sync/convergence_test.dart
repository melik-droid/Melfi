import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/db/tables.dart' show makeId;
import 'package:melfi/data/repos/categories_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/recurring_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/data/sync/account_set.dart';
import 'package:melfi/data/sync/record_codec.dart';
import 'package:melfi/data/sync/sync_engine.dart';
import 'package:melfi/data/sync/sync_server.dart';
import 'package:melfi/domain/recurrence.dart';
import 'package:melfi/domain/savings.dart';
import 'package:uuid/data.dart';
import 'package:uuid/uuid.dart';

import '../../support/devices.dart';
import '../../support/fake_sync_server.dart';

/// More seeds than the fixed ones:
/// `--dart-define=FROM=41 --dart-define=TO=400`.
const _from = int.fromEnvironment('FROM', defaultValue: 1);
const _to = int.fromEnvironment('TO', defaultValue: 40);

/// Random days on three devices. At the end all hold the same records, and
/// these are what the users made of them: [_Diary] keeps its own account of
/// that, from what each action changed on its device.
///
/// A seed gives the same days each time, record ids included.
void main() {
  tearDown(() => makeId = const Uuid().v4);
  for (var seed = _from; seed <= _to; seed++) {
    test('seed $seed', () {
      final ids = Random(seed);
      makeId = () => const Uuid().v4(
        config: V4Options([
          for (var i = 0; i < 16; i++) ids.nextInt(256),
        ], null),
      );
      return _Days(seed).play();
    });
  }
}

/// A record as stored, a purchase with its installments.
typedef _Data = Map<String, Object?>;

/// Every record of a device, by kind and id.
typedef _Records = Map<(String kind, String id), _Data>;

/// One user's change of one record: what they saw, and what they made of it.
/// Null where the record was not there. [at] counts the steps.
typedef _Change = ({
  _Data? before,
  _Data? after,
  Object? by,
  int at,
  String step,
});

const _rules = 'recurring_rules';
const _movements = 'movements';

/// Taken from the design, so that what an action may do by itself is known.
enum _Action { other, deleteCategory, deleteRule }

class _Days {
  _Days(this.seed) : _random = Random(seed);

  final int seed;
  final Random _random;
  final _steps = <String>[];
  late final _diary = _Diary(_steps);

  DateTime _time = DateTime(2026, 11, 28, 10);
  late final FakeSyncServer _server;
  late final List<Device> _devices;

  /// The second tab of the first device.
  late final SyncEngine _tab;

  /// The day each device was last opened on.
  final _opened = <Device, int>{};

  /// What each device's user can still undo.
  final _undo = <Device, (String, Future<void> Function())>{};

  /// The devices whose engine is at work.
  final _busy = <Device>[];

  /// Whether a user is at it during a call. Calls overlap, and two actions at
  /// once would each see the other's changes as their own.
  var _acting = false;

  /// Actions since the current calls began.
  var _meanwhile = 0;
  var _amount = 100;

  int _below(int n) => _random.nextInt(n);
  bool _oneIn(int n) => _below(n) == 0;
  T _any<T>(List<T> list) => list[_below(list.length)];

  /// Never the same twice, so that a record shows which change it holds.
  int get _nextAmount => _amount += 1 + _below(9);

  static const _shortest = Duration(minutes: 11);

  void _pass(Duration by) {
    _time = _time.add(by);
    for (final device in _devices) {
      device.now = device.now.add(by);
    }
  }

  Future<void> play() async {
    _server = FakeSyncServer(clock: () => _time);
    _devices = await linkedDevices(_server, 3);
    _tab = _devices.first.newEngine();
    await _furnish(_devices.first);
    await settle(_devices);
    // Some clocks are wrong.
    if (seed % 4 == 0) _devices[2].now = _time.add(const Duration(days: 2));
    if (seed % 4 == 1) _devices[1].now = _time.add(const Duration(days: -2));
    _diary.start(await _read(_devices.first));
    try {
      _interrupt(true);
      for (var i = 0; i < 60; i++) {
        await _step();
      }
      _interrupt(false);
      for (final device in _devices) {
        device.offline = false;
      }
      await _check('at the end');
      // Nothing comes to light later.
      _pass(const Duration(days: 40));
      await _check('40 days later');
    } catch (_) {
      printOnFailure('Seed $seed:\n${_steps.join('\n')}');
      rethrow;
    }
  }

  Future<void> _furnish(Device on) async {
    await on.accounts.add(name: 'Banka', balanceKurus: 0);
    for (final name in ['Maximum', 'Bonus']) {
      await on.cards.add(
        name: name,
        bankName: 'Banka',
        theme: 0,
        limitKurus: 1000000,
        debtKurus: 0,
        statementDay: 25,
        dueDay: 5,
      );
    }
    await on.savings.addGoal(name: 'Tatil', targetKurus: 100000);
    for (final auto in [true, false]) {
      await on.rules.add(
        RuleDraft(
          kind: 'expense',
          name: 'Kira',
          amountKurus: _nextAmount,
          isVariable: false,
          schedule: Schedule(
            frequency: Frequency.monthly,
            dayOfMonth: 3 + _below(9),
            startDate: on.now,
          ),
          autoPost: auto,
          payment: PaymentRef(PaymentKind.account, cashAccountId),
          categoryId: seedId('cat-exp-9'),
        ),
      );
    }
  }

  /// While on, users act and calls fail during a run.
  void _interrupt(bool on) {
    if (!on) {
      _server.before = _server.after = null;
      return;
    }
    Future<void> hook(String call) async {
      if (_oneIn(5) && _meanwhile < 50 && !_acting) {
        // An engine that runs next to another one could read its clock during
        // the action, which sets it.
        final free = _busy.length == 1
            ? _devices
            : [..._devices.where((d) => !_busy.contains(d))];
        if (free.isNotEmpty) await _actMeanwhile(_any(free));
      }
      if (_oneIn(25)) throw const SyncOffline();
    }

    _server
      ..before = hook
      ..after = hook;
  }

  Future<void> _step() async {
    _pass(_shortest + Duration(minutes: _below(300)));
    final device = _any(_devices);
    switch (_below(20)) {
      case 0 || 1:
        final days = 1 + _below(9);
        _note(null, '$days days go by');
        _pass(Duration(days: days));
        _undo.clear();
      case 2 || 3:
        device.offline = !device.offline;
        _note(device, device.offline ? 'goes offline' : 'comes back');
      case 4 || 5 || 6 || 7:
        await _sync([(device, device.engine)]);
      case 8:
        await _sync([
          (device, device.engine),
          (_devices.first, _tab),
          if (_oneIn(2)) (_devices.last, _devices.last.engine),
        ]);
      case 9:
        await _late(device);
      case 10:
        await _any([_unheard, _early, _unanswered])(device);
      default:
        await _open(device);
        // The clock of an action is ahead of the calls before it.
        _pass(_shortest);
        await _act(device);
    }
  }

  Future<void> _sync(List<(Device, SyncEngine)> engines) async {
    _note(null, 'sync ${[for (final (d, _) in engines) _name(d)].join(' ')}');
    final before = await _account();
    _meanwhile = 0;
    await Future.wait([
      for (final (device, engine) in engines) _call(device, engine.run),
    ]);
    // What changes during a run was not there to be compared.
    if (engines.length == 1 && _meanwhile == 0) {
      final device = engines.single.$1;
      _diary.sent(before, await _account(), by: device);
    }
    // As the app does when a run brought something in.
    for (final device in {for (final (device, _) in engines) device}) {
      await _generate(device);
    }
  }

  Future<void> _generate(Device on) =>
      _noted(on, 'generates', () => on.rules.generate(on.now));

  /// Every record of the account.
  Future<_Records> _account() async {
    final (before, after) = (_server.before, _server.after);
    _server.before = _server.after = null;
    final set = await collectAccount(
      _server.as(syncUser),
      user: syncUser,
      schema: _devices.first.db.schemaVersion,
    );
    _server
      ..before = before
      ..after = after;
    return {for (final r in set.records) (r.kind, r.id): r.data};
  }

  /// A push that is long on its way: the user goes on and the device sends
  /// more before it gets there. To the server a late change is one made later
  /// than it was, so it carries nothing old and nobody else is at it meanwhile:
  /// it could win over what another device changed in between.
  Future<void> _late(Device device) async {
    _interrupt(false);
    device.offline = false;
    await _sync([(device, device.engine)]);
    await _open(device);
    _pass(_shortest);
    await _act(device);
    _server.stalls = (_) => true;
    _note(device, 'sends, and hears nothing');
    await _call(device, device.engine.run);
    _server.stalls = null;
    for (var i = 0; i < 3; i++) {
      _pass(_shortest);
      await _act(device);
    }
    await _sync([(device, device.engine)]);
    _pass(_shortest);
    _note(device, 'is heard after all');
    _server.arrive();
    _interrupt(true);
  }

  /// A rule is raised, or rests for some days, while another device that does
  /// not know goes on writing for it.
  Future<void> _unheard(Device device) async {
    final other = await _two(device);
    other.offline = true;
    await _open(device);
    _pass(_shortest);
    final rules = await device.rules.watchRules().first;
    if (rules.where((r) => r.pausedAt == null).toList()
        case [_, ...] && final running) {
      final rule = _any(running);
      final rests = _oneIn(2);
      final id = rule.id;
      if (rests) {
        await _noted(device, 'pauses $id', () => device.rules.pause(id));
      } else {
        await _noted(
          device,
          'raises $id',
          () => device.rules.update(id, _raised(rule)),
        );
        await _sync([(device, device.engine)]);
      }
      for (var i = 2 + _below(3); i > 0; i--) {
        _pass(Duration(days: 2 + _below(9)));
        await _open(other);
      }
      if (rests) {
        await _noted(device, 'resumes $id', () => device.rules.resume(id));
        await _sync([(device, device.engine)]);
      }
      _pass(_shortest);
    }
    other.offline = false;
    await _sync([(other, other.engine)]);
    _interrupt(true);
  }

  /// A rule is changed before the app has written what was due, while another
  /// device has.
  Future<void> _early(Device device) async {
    final other = await _two(device);
    other.offline = true;
    _pass(Duration(days: 3 + _below(10)));
    await _open(other);
    await _changeRule(device);
    await _open(device);
    await _sync([(device, device.engine)]);
    _pass(_shortest);
    other.offline = false;
    await _sync([(other, other.engine)]);
    _interrupt(true);
  }

  /// Two devices have written what was due, and one changes the rule. The reply
  /// to a push of its next run is lost, and then the other one changes the rule.
  Future<void> _unanswered(Device device) async {
    final other = await _two(device);
    device.offline = other.offline = true;
    _pass(Duration(days: 3 + _below(10)));
    await _open(device);
    if (_oneIn(2)) await _open(other);
    _pass(_shortest);
    await _changeRule(device);
    device.offline = other.offline = false;
    var heard = _below(2);
    _server.after = (call) async {
      if (call == 'push' && heard-- == 0) throw const SyncOffline();
    };
    await _sync([(device, device.engine)]);
    _server.after = null;
    await _sync([(other, other.engine)]);
    _pass(_shortest);
    await _changeRule(other);
    await _sync([(other, other.engine)]);
    _pass(_shortest);
    await _sync([(device, device.engine)]);
    _interrupt(true);
  }

  /// [device] and another one, returned, with nothing to tell each other.
  Future<Device> _two(Device device) async {
    final other = _any([..._devices.where((d) => d != device)]);
    _interrupt(false);
    for (final knows in [device, other]) {
      knows.offline = false;
      await _sync([(knows, knows.engine)]);
    }
    _undo.clear();
    return other;
  }

  Future<void> _changeRule(Device on) async {
    final rules = [
      ...(await on.rules.watchRules().first).where((r) => r.pausedAt == null),
    ];
    if (rules.isEmpty) return;
    final rule = _any(rules);
    final id = rule.id;
    switch (_below(6)) {
      case 0:
        await _noted(
          on,
          'deletes rule $id',
          () => on.rules.delete(id),
          kind: _Action.deleteRule,
        );
      case 1:
        await _noted(on, 'pauses $id', () => on.rules.pause(id));
      case 2:
        await _noted(on, 'pauses $id', () => on.rules.pause(id));
        await _noted(on, 'resumes $id', () => on.rules.resume(id));
      default:
        await _noted(
          on,
          'raises $id',
          () => on.rules.update(id, _raised(rule)),
        );
    }
  }

  Future<void> _call(Device device, Future<bool> Function() call) async {
    if (_busy.isEmpty) _meanwhile = 0;
    _busy.add(device);
    try {
      await call();
    } on SyncOffline {
      _note(device, 'was cut off');
    } finally {
      _busy.remove(device);
    }
  }

  /// The first time a day: pull if possible, then generate.
  Future<void> _open(Device on, {bool pull = true}) async {
    final day = on.now.year * 400 + on.now.month * 31 + on.now.day;
    if (_opened[on] == day) return;
    _opened[on] = day;
    if (pull) await _call(on, on.engine.pull);
    await _noted(on, 'opens', () => on.rules.generate(on.now));
  }

  /// An action while calls are under way, a second after the one before. It
  /// lies before the call in time: the call has already read the clock.
  Future<void> _actMeanwhile(Device on) async {
    _acting = true;
    final back = _shortest - Duration(seconds: ++_meanwhile);
    on.now = on.now.subtract(back);
    try {
      await _open(on, pull: false);
      await _act(on);
    } finally {
      on.now = on.now.add(back);
      _acting = false;
    }
  }

  Future<void> _check(String when) async {
    for (final device in _devices) {
      await _open(device);
    }
    await settle(_devices);
    // What a pull freed is written now, and by all.
    for (final device in _devices) {
      await _generate(device);
    }
    await settle(_devices);
    _diary.check(
      await _read(_devices.first),
      await _devices.first.session.overwritten(),
      when,
      _devices.first.db,
    );
  }

  // Noting

  String _name(Device device) => 'ABC'[_devices.indexOf(device)];

  void _note(Device? on, String what) => _steps.add(
    '${_steps.length} $_time ${on == null ? '' : '${_name(on)} '}$what',
  );

  Future<_Records> _read(Device on) async => {
    for (final r in await RecordCodec(on.db).readAll()) (r.kind, r.id): r.data,
  };

  /// Does [action], and enters in the diary what it changed. What the app
  /// refuses did not happen.
  Future<void> _noted(
    Device on,
    String what,
    Future<void> Function() action, {
    _Action kind = _Action.other,
  }) async {
    final before = await _read(on);
    var step = what;
    try {
      await action();
    } on StateError {
      step = '$what: refused';
    } on DuplicateCategoryName {
      step = '$what: refused';
    }
    _note(on, '$step${_busy.isEmpty ? '' : ' (during calls)'}');
    _diary.enter(before, await _read(on), kind, by: on);
  }

  // What a user does

  /// Not by id: ids are random, and a seed should play out the same each time.
  static int _newestFirst(Movement a, Movement b) {
    final byTime = b.createdAt.compareTo(a.createdAt);
    return byTime != 0 ? byTime : b.amountKurus.compareTo(a.amountKurus);
  }

  Future<void> _act(Device on) async {
    if (_undo[on] case (final what, final undo) when _oneIn(2)) {
      _undo.remove(on);
      return _noted(on, 'undoes: $what', undo);
    }
    // Few to choose from, so that devices often mean the same one.
    final own = [
      ...(await on.categories.watchAll().first).reversed
          .where((c) => c.kind == 'expense' && !c.isFallback)
          .take(3),
    ];
    final accounts = await on.accounts.watchActive().first;
    final cards = await on.cards.watchActive().first;
    final moves = [
      ...(await on.moves.watchAll().first
            ..sort(_newestFirst))
          .where((m) => m.purchaseId == null)
          .take(8),
    ];
    final purchases = await on.moves.watchPurchases().first;
    final rules = await on.rules.watchRules().first;
    final pending = await on.rules.watchPending().first;
    final asides = await on.savings.watchSetAsides().first;
    final goals = await on.savings.watchGoals().first;

    PaymentRef account() => PaymentRef(PaymentKind.account, _any(accounts).id);
    PaymentRef card() => PaymentRef(PaymentKind.card, _any(cards).id);
    EntryDraft entry({int parts = 1}) => EntryDraft(
      kind: EntryKind.expense,
      amountKurus: _nextAmount * parts,
      date: on.now,
      categoryId: own.isEmpty ? _other : _any(own).id,
      payment: parts > 1 || _oneIn(3) ? card() : account(),
      installments: parts,
    );
    TransferDraft transfer() => TransferDraft(
      fromId: accounts.first.id,
      toId: accounts.last.id,
      amountKurus: _nextAmount,
      date: on.now,
    );
    int parts() => 2 + _below(5);
    RuleDraft rule() {
      final frequency = _any([
        Frequency.weekly,
        Frequency.monthly,
        Frequency.monthly,
        Frequency.custom,
      ]);
      final ends = _any(['never', 'never', 'until', 'count']);
      return RuleDraft(
        kind: 'expense',
        name: 'Kural',
        amountKurus: _nextAmount,
        isVariable: false,
        schedule: Schedule(
          frequency: frequency,
          weekday: 1 + _below(7),
          dayOfMonth: frequency == Frequency.monthly ? _below(29) : null,
          intervalCount: 1 + _below(9),
          intervalUnit: IntervalUnit.day,
          startDate: on.now,
        ),
        endKind: ends,
        endDate: on.now.add(Duration(days: _below(40))),
        remaining: 1 + _below(4),
        autoPost: _oneIn(2),
        payment: _oneIn(4) ? card() : account(),
        categoryId: own.isEmpty ? _other : _any(own).id,
      );
    }

    /// Does [action]; what it returns undoes it.
    Future<void> act(
      String what,
      Future<Future<void> Function()?> Function() action, {
      _Action kind = _Action.other,
    }) async {
      _undo.remove(on);
      await _noted(on, what, () async {
        if (await action() case final undo?) _undo[on] = (what, undo);
      }, kind: kind);
    }

    switch (_below(29)) {
      case 0 || 1 || 2:
        await act('spends', () async {
          final ref = await on.moves.add(entry());
          return () => on.moves.remove(ref);
        });
      case 3:
        await act('transfers', () async {
          await on.moves.add(transfer());
          return null;
        });
      case 4 || 5 || 6 when moves.isNotEmpty:
        final ref = MoveRef(_any(moves).id);
        final draft = switch (_below(6)) {
          0 => transfer(),
          1 => entry(parts: parts()),
          _ => entry(),
        };
        await act('edits $ref', () async {
          final edit = await on.moves.replace(ref, draft);
          return () => on.moves.undoReplace(edit);
        });
      case 7 || 8 when moves.isNotEmpty || purchases.isNotEmpty:
        final ref = _any<EntryRef>([
          for (final m in moves) MoveRef(m.id),
          for (final p in purchases) PurchaseRef(p.id),
        ]);
        await act('deletes $ref', () async {
          await on.moves.remove(ref);
          return () => on.moves.restore(ref);
        });
      case 9:
        await act('buys in parts', () async {
          await on.moves.add(entry(parts: parts()));
          return null;
        });
      case 10 || 11 when purchases.isNotEmpty:
        final ref = PurchaseRef(_any(purchases).id);
        final draft = entry(parts: _oneIn(6) ? 1 : parts());
        await act('edits $ref to ${draft.installments}', () async {
          final edit = await on.moves.replace(ref, draft);
          return () => on.moves.undoReplace(edit);
        });
      case 12:
        final name = 'K${_below(5)}';
        await act('adds category $name', () async {
          await on.categories.add(kind: 'expense', name: name, icon: 'book');
          return null;
        });
      case 13 when own.isNotEmpty:
        final category = _any(own);
        final name = 'K${_below(5)}';
        await act('renames ${category.id} to $name', () async {
          await on.categories.update(
            category.id,
            name: name,
            icon: 'book',
            keywords: const [],
            monthlyLimitKurus: _nextAmount,
          );
          return () => on.categories.restore(category);
        });
      case 14 || 15 when own.isNotEmpty:
        final category = _any(own);
        await act('deletes category ${category.id}', () async {
          final removal = await on.categories.delete(category.id);
          return () => on.categories.undoDelete(removal);
        }, kind: _Action.deleteCategory);
      case 16:
        await act('adds a rule', () async {
          final id = await on.rules.add(rule());
          return () => on.rules.undoAdd(id);
        });
      case 17 || 18 when rules.isNotEmpty:
        final old = _any(rules);
        final draft = rule();
        await act('edits rule ${old.id}', () async {
          final wrote = await on.rules.update(old.id, draft);
          return () => on.rules.restore(old, remove: wrote);
        });
      case 19 when rules.isNotEmpty:
        final old = _any(rules);
        final paused = old.pausedAt != null;
        await act('${paused ? 'resumes' : 'pauses'} ${old.id}', () async {
          var wrote = const <String>[];
          if (paused) {
            wrote = await on.rules.resume(old.id);
          } else {
            await on.rules.pause(old.id);
          }
          return () => on.rules.restore(old, remove: wrote);
        });
      case 20 when rules.isNotEmpty:
        final id = _any(rules).id;
        await act('deletes rule $id', () async {
          final removal = await on.rules.delete(id);
          return () => on.rules.undoDelete(removal);
        }, kind: _Action.deleteRule);
      case 21 || 22 when pending.isNotEmpty:
        final record = _any(pending);
        final skips = _oneIn(3);
        await act('${skips ? 'skips' : 'confirms'} ${record.id}', () async {
          if (skips) {
            await on.rules.skip(record.id);
          } else {
            await on.rules.approve(record.id, _nextAmount);
          }
          return () => on.rules.reopen(record.id, record.amountKurus);
        });
      case 23 when goals.isNotEmpty:
        final goal = GoalRef(goals.first.id);
        final id = _any(accounts).id;
        final held = heldIn(goal, id, asides);
        if (held > 0 && _oneIn(2)) {
          await act('takes back', () async {
            await on.savings.takeBack(
              goal,
              accountId: id,
              amountKurus: 1 + _below(held),
              date: on.now,
            );
            return null;
          });
        } else {
          await act('sets aside', () async {
            final aside = await on.savings.setAside(
              goal,
              accountId: accounts.first.id,
              amountKurus: _nextAmount,
              date: on.now,
              moveToAccountId: _oneIn(3) ? accounts.last.id : null,
            );
            return () => on.savings.undoSetAside(aside);
          });
        }
      case 24 when asides.isNotEmpty:
        final id = _any(asides).id;
        await act('removes set-aside $id', () async {
          await on.savings.removeRecord(id);
          return () => on.savings.restoreRecord(id);
        });
      case 25:
        final id = _any(cards).id;
        final cut = DateTime(2026, 11, 25);
        await act('enters the statement of $id', () async {
          final old = await on.statements.save(id, cut, _nextAmount);
          return () => on.statements.undoSave(id, cut, old);
        });
      case 26:
        await act('corrects a debt, and a setting', () async {
          await on.cards.correctDebt(_any(cards).id, _nextAmount);
          await on.db.setSetting(dueWarnDaysKey, '$_nextAmount');
          return null;
        });
      case 27 || 28 when rules.isNotEmpty:
        final old = _any(rules);
        await act('raises ${old.id}', () async {
          final wrote = await on.rules.update(old.id, _raised(old));
          return () => on.rules.restore(old, remove: wrote);
        });
    }
  }

  /// [rule] with another amount and nothing else.
  RuleDraft _raised(RecurringRule rule) => RuleDraft(
    kind: rule.kind,
    name: rule.name,
    amountKurus: _nextAmount,
    isVariable: rule.isVariable,
    schedule: Schedule.of(rule),
    endKind: rule.endKind,
    endDate: rule.endDate,
    remaining: rule.endKind == 'count' ? 1 + _below(4) : null,
    autoPost: rule.autoPost,
    payment: rule.cardId == null
        ? PaymentRef(PaymentKind.account, rule.accountId!)
        : PaymentRef(PaymentKind.card, rule.cardId!),
    categoryId: rule.categoryId,
  );
}

/// What the users did, apart from anything sync notes, and so what they expect
/// to find: each record as its last change left it.
class _Diary {
  _Diary(this._steps);

  final List<String> _steps;

  /// By record, in the order of time. The first is how the record was at the
  /// start.
  final _changes = <(String, String), List<_Change>>{};

  /// What rules wrote on any device.
  final _generated = <(String, String), _Data>{};

  /// The step in which a device wrote one of [_generated].
  final _written = <((String, String), Object), int>{};

  /// What a device sent though its rule does not say so.
  final _wrong = <String>[];

  void start(_Records records) {
    for (final MapEntry(:key, :value) in records.entries) {
      _changes[key] = [
        (before: null, after: value, by: null, at: 0, step: 'start'),
      ];
    }
  }

  /// Enters what one action changed on its device.
  void enter(
    _Records before,
    _Records after,
    _Action action, {
    required Object by,
  }) {
    for (final key in {...before.keys, ...after.keys}) {
      final (old, now) = (before[key], after[key]);
      if (_equal(old, now)) continue;
      if (old == null && now!['generated'] == 1) {
        _generated[key] = now;
        _written[(key, by)] = _steps.length;
        continue;
      }
      if (old != null && now != null) {
        // Conflict rule 7: deleting a category moves its records, which is no
        // change of theirs.
        if (action == _Action.deleteCategory &&
            _equal(old, now, category: false)) {
          continue;
        }
        // Rule 10: nor is deleting a rule one of its waiting records.
        if (action == _Action.deleteRule && old['status'] == 'pending') {
          continue;
        }
      }
      (_changes[key] ??= []).add((
        before: old,
        after: now,
        by: by,
        at: _steps.length,
        step: _steps.last,
      ));
    }
  }

  /// Compares what rules wrote on [by] and it has now sent with the rule as the
  /// account has it. Rule 4: what a device wrote for a rule that another one
  /// has changed since follows that change, unless it was sent before. With a
  /// rule as its own user left it, a device keeps what it wrote, and also what
  /// it wrote before its user's own change of the rule: that went out, and the
  /// rule may say since that these dates are written.
  void sent(_Records before, _Records after, {required Object by}) {
    for (final MapEntry(:key, value: record) in after.entries) {
      if (before.containsKey(key) || record['generated'] != 1) continue;
      final ruleKey = (_rules, '${record['rule_id']}');
      final rule = after[ruleKey]!;
      if (_changes[ruleKey]!.any(
        (c) =>
            c.by == by &&
            (c.at >= _written[(key, by)]! ||
                _equal(c.after, rule, category: false)),
      )) {
        continue;
      }
      final through = rule['generated_through'] as String?;
      final date = record['rule_date']! as String;
      if (record['amount_kurus'] != rule['amount_kurus'] ||
          through != null && date.compareTo(through) <= 0) {
        _wrong.add('After ${_steps.last} sent $key\n$record\nfor $rule');
      }
    }
  }

  void check(
    _Records found,
    List<OverwrittenVersion> overwritten,
    String when,
    AppDatabase db,
  ) {
    final lost = <(String, String), List<_Data>>{};
    for (final version in overwritten) {
      (lost[(version.kind, version.recordId)] ??= []).add(version.data);
    }
    final problems = <String>[
      for (final MapEntry(:key, value: changes) in _changes.entries)
        if (_is(found, key, found[key], changes.last.after, atEnd: true)) ...[
          for (final (i, change) in changes.indexed)
            if (_silentlyLost(found, key, i, lost[key] ?? const []))
              'Lost without a word: $key of ${change.step}\n${change.after}',
        ] else
          '$key is ${found[key]}\nafter ${_history(changes)}',
      ..._unknown(found),
      ..._twice(found),
      ..._missing(found, db),
      ..._mixedPurchases(found),
      ..._wrong,
    ];
    expect(problems.join('\n\n'), isEmpty, reason: when);
  }

  /// Whether a version a user made is not here, was not seen by anyone who
  /// changed the record later, and cannot be brought back. One that only went
  /// back to an earlier version held nothing new: the account may still have
  /// that one, so there is no conflict to list (conflict rule 3).
  bool _silentlyLost(
    _Records found,
    (String, String) key,
    int index,
    List<_Data> lost,
  ) {
    final changes = _changes[key]!;
    final change = changes[index];
    bool isThis(_Data? other, {bool atEnd = false}) =>
        _is(found, key, other, change.after, atEnd: atEnd);
    final wentBack = changes
        .take(index)
        .any(
          (c) =>
              _equal(c.after, change.after) ||
              (c.by == change.by && _equal(c.before, change.after)),
        );
    return !isThis(found[key], atEnd: true) &&
        !wentBack &&
        !lost.any(isThis) &&
        !changes
            .skip(index + 1)
            .any((c) => isThis(c.before) || isThis(c.after));
  }

  String _history(List<_Change> changes) =>
      [for (final c in changes) '\n  ${c.step}: ${c.after}'].join();

  /// Whether [actual] is the record a user left as [wanted], but for what the
  /// rules let every device do to it. A version from before the end may show
  /// what no longer holds.
  bool _is(
    _Records found,
    (String, String) key,
    _Data? actual,
    _Data? wanted, {
    required bool atEnd,
  }) {
    if (actual == null || wanted == null) return actual == wanted;
    final parts = (actual['movements'], wanted['movements']);
    if (parts case (final List<Object?> a, final List<Object?> b)) {
      if (a.length != b.length) return false;
      for (final (i, part) in a.indexed) {
        if (!_is(found, key, part! as _Data, b[i]! as _Data, atEnd: atEnd)) {
          return false;
        }
      }
    }
    for (final column in {...actual.keys, ...wanted.keys}) {
      if (_times.contains(column) || column == 'movements') continue;
      final (a, b) = (actual[column], wanted[column]);
      if (a == b) continue;
      final allowed = switch (column) {
        // Rule 7: the records of a deleted category are in "Diğer". One sent
        // from there stays when the category comes back; `scenarios_test.dart`
        // has that as an open point.
        'category_id' => a == _other && _wasDeleted(('categories', '$b')),
        // Rule 5: of two categories with one name, one gets a number.
        'name' || 'name_key' when key.$1 == 'categories' =>
          _unnumbered(a) == _unnumbered(b),
        // Rule 10: what waits for a deleted rule goes with it.
        'deleted_at' =>
          b == null &&
              wanted['status'] == 'pending' &&
              _wasDeleted((_rules, '${wanted['rule_id']}')) &&
              !(atEnd &&
                  found[(_rules, wanted['rule_id'])]!['deleted_at'] == null),
        _ => false,
      };
      if (!allowed) return false;
    }
    return true;
  }

  bool _wasDeleted((String, String) key) =>
      _changes[key]?.any((c) => c.after?['deleted_at'] != null) ?? false;

  /// Nothing is there that neither a user nor a rule wrote.
  Iterable<String> _unknown(_Records found) => [
    for (final key in found.keys)
      if (!_changes.containsKey(key) && !_generated.containsKey(key))
        'Nobody made $key: ${found[key]}',
  ];

  Iterable<_Data> _live(_Records found, Object? ruleId) => [
    for (final MapEntry(:key, :value) in found.entries)
      if (key.$1 == _movements &&
          value['rule_id'] == ruleId &&
          value['deleted_at'] == null)
        value,
  ];

  /// No rule has two live records for one date, nor two of its own making in a
  /// month when it falls once a month.
  Iterable<String> _twice(_Records found) sync* {
    for (final (kind, id) in found.keys) {
      if (kind != _rules) continue;
      final live = _live(found, id);
      final dates = [for (final m in live) m['rule_date']];
      if (dates.toSet().length != dates.length) yield 'Twice: $id on $dates';
      final monthly = _changes[(kind, id)]!.every(
        (c) => c.after!['frequency'] == 'monthly',
      );
      if (!monthly) continue;
      final months = [
        for (final m in live)
          if (m['generated'] == 1) '${m['rule_date']}'.substring(0, 7),
      ];
      if (months.toSet().length != months.length) {
        yield 'Two in a month: $id on $dates';
      }
    }
  }

  /// A record that a rule wrote and no user touched is still there, unless
  /// some version of the rule does not write it.
  Iterable<String> _missing(_Records found, AppDatabase db) sync* {
    for (final MapEntry(:key, value: wrote) in _generated.entries) {
      if (_changes.containsKey(key)) continue;
      final actual = found[key];
      if (actual != null && actual['deleted_at'] == null) continue;
      final ruleId = wrote['rule_id']! as String;
      final date = DateTime.parse(wrote['rule_date']! as String);
      final versions = [
        for (final c in _changes[(_rules, ruleId)]!)
          db.recurringRules.map(c.after!),
      ];
      final linked = [
        for (final MapEntry(key: other, :value) in found.entries)
          if (other != key && value['rule_id'] == ruleId)
            (
              date: DateTime.parse(value['rule_date']! as String),
              live: value['deleted_at'] == null,
            ),
      ];
      if (versions.any((rule) => !fallsOn(rule, date, others: linked))) {
        continue;
      }
      // Rule 10 again: it waited, and its rule is gone.
      if (wrote['status'] == 'pending' &&
          found[(_rules, ruleId)]!['deleted_at'] != null) {
        continue;
      }
      yield 'Missing: $key $wrote\nis $actual';
    }
  }

  /// The installments of a purchase always make up its total.
  Iterable<String> _mixedPurchases(_Records found) => [
    for (final MapEntry(:key, :value) in found.entries)
      if (value['movements'] case final List<Object?> parts)
        if (parts.length != value['count'] ||
            parts.fold(
                  0,
                  (sum, p) => sum + ((p! as _Data)['amount_kurus']! as int),
                ) !=
                value['total_kurus'])
          'Mixed: $key $value',
  ];
}

final _other = seedId('cat-exp-10');

/// Columns that say when a row was written or looked at, not what it holds.
const _times = {'updated_at', 'generated_through'};

String _unnumbered(Object? name) =>
    '$name'.replaceFirst(RegExp(r'( \(\d+\))+$'), '');

bool _equal(Object? a, Object? b, {bool category = true}) => switch ((a, b)) {
  (final Map<String, Object?> a, final Map<String, Object?> b) =>
    {...a.keys, ...b.keys}.every(
      (column) =>
          _times.contains(column) ||
          (!category && column == 'category_id') ||
          _equal(a[column], b[column], category: category),
    ),
  (final List<Object?> a, final List<Object?> b) =>
    a.length == b.length &&
        a.indexed.every((e) => _equal(e.$2, b[e.$1], category: category)),
  _ => a == b,
};
