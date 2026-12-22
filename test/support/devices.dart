import 'dart:math';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/change_tracking.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/repos/accounts_repo.dart';
import 'package:melfi/data/repos/auto_backups_repo.dart';
import 'package:melfi/data/repos/backup_repo.dart';
import 'package:melfi/data/repos/cards_repo.dart';
import 'package:melfi/data/repos/categories_repo.dart';
import 'package:melfi/data/repos/debts_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/recurring_repo.dart';
import 'package:melfi/data/repos/savings_repo.dart';
import 'package:melfi/data/repos/statements_repo.dart';
import 'package:melfi/data/sync/account_switch.dart';
import 'package:melfi/data/sync/record_codec.dart';
import 'package:melfi/data/sync/sync_engine.dart';
import 'package:melfi/data/sync/sync_server.dart';
import 'package:melfi/data/sync/sync_store.dart';

import 'db.dart';
import 'fake_sync_server.dart';

/// Who every device here is signed in as.
const syncUser = 'user';

/// A device of [syncUser] with its own database, clock and connection. The
/// database closes when the test ends.
class Device {
  Device(FakeSyncServer server) : now = server.clock() {
    addTearDown(db.close);
    session = _Line(this, server);
  }

  /// This device's clock. It starts at the server's time.
  DateTime now;

  /// While on, no call of this device reaches the server.
  /// [FakeSyncServer.offline] is for all devices.
  bool offline = false;

  /// Who is signed in here, or null. Another tab can change it at any time.
  String? user = syncUser;

  /// How often the engine said that another set took the records' place.
  int replaced = 0;

  late final SyncServer session;
  late final AppDatabase db = testDb(clock: () => now);
  late final store = SyncStore(db);
  late final backups = AutoBackupsRepo(db, BackupRepo(db));
  late final SyncEngine engine = newEngine();

  late final moves = MovesRepo(db);
  late final cards = CardsRepo(db);
  late final accounts = AccountsRepo(db);
  late final categories = CategoriesRepo(db);
  late final rules = RecurringRepo(db);
  late final statements = StatementsRepo(db);
  late final debts = DebtsRepo(db);
  late final savings = SavingsRepo(db);

  late final AccountSwitch switcher = AccountSwitch(
    db: db,
    store: store,
    server: session,
    backups: backups,
    engine: engine,
    onReplaced: () async => replaced++,
  );

  /// Another device with this one's database as it is now, the name it has for
  /// the account included: a phone set up from a backup of another phone.
  Future<Device> copy(FakeSyncServer server) async {
    final other = Device(server)..now = now;
    await other.db.transaction(() async {
      await other.db.customStatement('PRAGMA defer_foreign_keys = ON');
      // Without an account nothing is noted; the state comes last.
      final tables = [...db.allTables]
        ..remove(db.syncState)
        ..add(db.syncState);
      for (final table in tables) {
        final name = table.actualTableName;
        await other.db.customStatement('DELETE FROM "$name"');
        for (final row
            in await db.customSelect('SELECT * FROM "$name"').get()) {
          final columns = row.data.keys.map((c) => '"$c"').join(', ');
          final values = row.data.keys.map((_) => '?').join(', ');
          await other.db.customStatement(
            'INSERT INTO "$name" ($columns) VALUES ($values)',
            [...row.data.values],
          );
        }
      }
    });
    return other;
  }

  /// Another engine on this database, as a second browser tab has.
  SyncEngine newEngine() => SyncEngine(
    db: db,
    store: SyncStore(db),
    server: session,
    backups: backups,
    onReplaced: () async => replaced++,
  );
}

/// The device's connection.
class _Line implements SyncServer {
  _Line(this.device, this.server);

  final Device device;
  final FakeSyncServer server;

  @override
  String? get userId => device.user;

  /// Makes [call] for who is signed in now, whoever is when it arrives.
  Future<T> _call<T>(Future<T> Function(SyncServer account) call) async {
    if (device.offline) throw const SyncOffline();
    if (userId case final user?) return call(server.as(user));
    throw const SyncSignedOut();
  }

  @override
  Future<List<PushResult>> push({
    required int epoch,
    required String device,
    required int schema,
    required DateTime now,
    required List<OutgoingRecord> records,
  }) => _call(
    (account) => account.push(
      epoch: epoch,
      device: device,
      schema: schema,
      now: now,
      records: records,
    ),
  );

  @override
  Future<PullPage> pull({
    required int schema,
    required int after,
    int limit = 500,
  }) => _call(
    (account) => account.pull(schema: schema, after: after, limit: limit),
  );

  @override
  Future<int> startReplacement({
    required int epoch,
    required int lastNo,
    required int schema,
  }) => _call(
    (account) =>
        account.startReplacement(epoch: epoch, lastNo: lastNo, schema: schema),
  );

  @override
  Future<void> addToReplacement({
    required int replacement,
    required String device,
    required DateTime now,
    required int firstNo,
    required List<OutgoingRecord> records,
  }) => _call(
    (account) => account.addToReplacement(
      replacement: replacement,
      device: device,
      now: now,
      firstNo: firstNo,
      records: records,
    ),
  );

  @override
  Future<void> commitReplacement({
    required int replacement,
    required int count,
  }) => _call(
    (account) =>
        account.commitReplacement(replacement: replacement, count: count),
  );

  @override
  Future<List<OverwrittenVersion>> overwritten() =>
      _call((account) => account.overwritten());

  @override
  Future<void> deleteAccount() => _call((account) => account.deleteAccount());
}

/// [count] devices on one account, all with the same records: those of the
/// first, which the others took over (each has a backup of its own from that).
Future<List<Device>> linkedDevices(FakeSyncServer server, int count) async {
  final devices = [for (var i = 0; i < count; i++) Device(server)];
  await uploadAll(devices.first);
  for (final device in devices.skip(1)) {
    await device.store.link(syncUser);
    await device.engine.run();
    device.replaced = 0;
  }
  return devices;
}

/// Links [device] and puts its records in place of what the account holds.
Future<void> uploadAll(Device device) async {
  final Device(:db, :store, :session) = device;
  final account = await session.pull(schema: db.schemaVersion, after: 0);
  var lastNo = account.cursor;
  for (var more = account.more; more;) {
    final page = await session.pull(schema: db.schemaVersion, after: lastNo);
    lastNo = page.cursor;
    more = page.more;
  }
  await store.link(syncUser);
  final replacement = await session.startReplacement(
    epoch: account.epoch,
    lastNo: lastNo,
    schema: db.schemaVersion,
  );
  final records = [
    for (final r in await RecordCodec(db).readAll())
      OutgoingRecord(
        kind: r.kind,
        id: r.id,
        data: r.data,
        changedAt: r.changedAt,
        version: 0,
      ),
  ];
  for (var i = 0; i < records.length; i += 200) {
    await session.addToReplacement(
      replacement: replacement,
      device: await store.device(),
      now: db.now(),
      firstNo: i + 1,
      records: records.sublist(i, min(i + 200, records.length)),
    );
  }
  await session.commitReplacement(
    replacement: replacement,
    count: records.length,
  );
  await db.transaction(() async {
    await db.delete(db.syncEntries).go();
    for (final (i, r) in records.indexed) {
      await db
          .into(db.syncEntries)
          .insert(
            SyncEntriesCompanion.insert(
              kind: r.kind,
              recordId: r.id,
              serverNo: Value(i + 1),
              waiting: false,
              changedAt: r.changedAt,
            ),
          );
    }
    await store.place(epoch: replacement, cursor: records.length);
  });
}

/// Every synced record of [device] as 'table id', without what each device
/// keeps for itself: when it wrote a row, and how far it looked at a rule.
///
/// A deleted record that waited for a deleted rule only says that it is
/// deleted, not when, nor its category. Every device drops these rows by
/// itself, so both depend on what it knew at that moment. Nobody sees such a
/// row, and undoing the deletion is a noted change that brings its own values.
Future<Map<String, Map<String, Object?>>> syncedRows(Device device) async {
  final db = device.db;
  final all = <String, Map<String, Object?>>{};
  for (final table in db.dataTables) {
    final name = table.actualTableName;
    final rows = await db.customSelect('SELECT * FROM "$name"').get();
    for (final row in rows) {
      final id = row.data[table == db.settings ? 'key' : 'id'];
      if (table == db.settings && !syncedSettings.contains(id)) continue;
      all['$name $id'] = {...row.data}
        ..remove('updated_at')
        ..remove('generated_through');
    }
  }
  for (final row in all.values) {
    if (row['status'] != 'pending' || row['deleted_at'] == null) continue;
    if (all['recurring_rules ${row['rule_id']}']?['deleted_at'] == null) {
      continue;
    }
    row
      ..['deleted_at'] = 'with its rule'
      ..remove('category_id');
  }
  return all;
}

/// All [devices] hold the same records.
Future<void> expectSame(List<Device> devices) async {
  final first = await syncedRows(devices.first);
  for (final (i, device) in devices.indexed.skip(1)) {
    final rows = await syncedRows(device);
    expect(rows.keys.toSet(), first.keys.toSet(), reason: 'device $i');
    for (final MapEntry(:key, :value) in rows.entries) {
      expect(value, first[key], reason: 'device $i, $key');
    }
  }
}

/// Runs all [devices] until nothing waits on any, which has to come soon, and
/// checks that they hold the same records.
Future<void> settle(List<Device> devices) async {
  Future<int> waiting() async {
    var count = 0;
    for (final device in devices) {
      count += (await device.store.waiting()).length;
    }
    return count;
  }

  for (var round = 0; round < 6; round++) {
    for (final device in devices) {
      await device.engine.run();
    }
    if (await waiting() == 0) break;
  }
  expect(await waiting(), 0, reason: 'still waiting after 6 rounds');
  // The last to send was the last to know.
  for (final device in devices) {
    await device.engine.run();
  }
  expect(await waiting(), 0, reason: 'waiting again');
  await expectSame(devices);
}
