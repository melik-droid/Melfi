import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../db/providers.dart';

const _account = 'account';
const _applying = 'applying';

/// The account this device is linked to, and what waits to be sent there. The
/// triggers of `changeTracking` do the noting.
class SyncStore {
  SyncStore(this.db);

  final AppDatabase db;

  SimpleSelectStatement<$SyncStateTable, SyncStateRow> _accountRow() =>
      db.select(db.syncState)..where((s) => s.key.equals(_account));

  /// The linked account's id, or null without one.
  Future<String?> account() async =>
      (await _accountRow().getSingleOrNull())?.value;

  Stream<String?> watchAccount() =>
      _accountRow().watchSingleOrNull().map((row) => row?.value).distinct();

  /// From here on, changes are noted for [accountId].
  Future<void> link(String accountId) => db
      .into(db.syncState)
      .insertOnConflictUpdate(
        SyncStateCompanion.insert(key: _account, value: accountId),
      );

  /// Forgets the account and everything noted for it. The records stay.
  Future<void> unlink() => db.transaction(() async {
    await db.delete(db.syncState).go();
    await db.delete(db.syncEntries).go();
  });

  /// The records changed here and not sent yet.
  Future<List<SyncEntry>> waiting() =>
      (db.select(db.syncEntries)..where((e) => e.waiting.equals(true))).get();

  /// How many records wait. The triggers write behind Drift's back, so a write
  /// to any data table asks again.
  Stream<int> watchWaiting() => db
      .customSelect(
        'SELECT COUNT(*) AS n FROM sync_entries WHERE waiting = 1',
        readsFrom: {db.syncEntries, ...db.dataTables},
      )
      .watchSingle()
      .map((row) => row.read<int>('n'))
      .distinct();

  /// Runs [change] in a transaction whose writes are not noted: they came from
  /// the account, or every device makes them by itself. The flag never outlives
  /// the transaction, even if it fails.
  Future<T> applying<T>(Future<T> Function() change) =>
      db.transaction(() async {
        final flag = db.select(db.syncState)
          ..where((s) => s.key.equals(_applying));
        // Already on inside another one, which then turns it off.
        if (await flag.getSingleOrNull() != null) return change();
        await db
            .into(db.syncState)
            .insert(SyncStateCompanion.insert(key: _applying, value: '1'));
        final result = await change();
        await (db.delete(
          db.syncState,
        )..where((s) => s.key.equals(_applying))).go();
        return result;
      });
}

final syncStoreProvider = Provider<SyncStore>(
  (ref) => SyncStore(ref.watch(databaseProvider)),
);
