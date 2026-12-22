import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../db/providers.dart';
import '../db/tables.dart';

const _account = 'account';
const _applying = 'applying';
const _device = 'device';
const _epoch = 'epoch';
const _cursor = 'cursor';
const _again = 'again';
const _lastSync = 'last_sync';
const _left = 'left';

/// How far this device has read the account. Another tab can move it while a
/// step waits for the server, so that step compares it before it writes.
///
/// `device` is null without an account. `epoch` is 0 before the first set.
/// `again` is there while the account has to be read from the start, and is
/// another one each time that is asked.
typedef SyncPlace = ({String? device, int epoch, int cursor, String? again});

/// The linked account, or null, and whether the user signed out of it. Someone
/// who did is not asked to sign in again.
typedef SyncLink = ({String? account, bool left});

/// All that is noted of a link; see [SyncStore.notes].
typedef SyncNotes = ({List<SyncStateRow> state, List<SyncEntry> entries});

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

  Future<SyncLink> linked() async =>
      _linkOf(await db.select(db.syncState).get());

  Stream<SyncLink> watchLinked() =>
      db.select(db.syncState).watch().map(_linkOf).distinct();

  SyncLink _linkOf(List<SyncStateRow> rows) {
    final state = {for (final row in rows) row.key: row.value};
    return (account: state[_account], left: state.containsKey(_left));
  }

  /// Notes that the user signed out of the linked account, or is back in it.
  /// The link stays, and changes go on being noted. Another link starts without
  /// it. Does nothing without an account.
  Future<void> leave(bool left) => db.transaction(() async {
    if (!left) {
      await (db.delete(db.syncState)..where((s) => s.key.equals(_left))).go();
    } else if (await account() != null) {
      await _write(_left, '1');
    }
  });

  /// From here on, changes are noted for [accountId]. What was noted for
  /// another account means nothing to this one, so it goes. [device] is what
  /// this device already called itself to the server, if it did.
  Future<void> link(String accountId, {String? device}) =>
      db.transaction(() async {
        if (await account() == accountId) return;
        await unlink();
        await _write(_account, accountId);
        if (device != null) await _write(_device, device);
      });

  /// Forgets the account and everything noted for it. The records stay.
  Future<void> unlink() => db.transaction(() async {
    // `applying` belongs to the transaction around this one, not to the account.
    await (db.delete(
      db.syncState,
    )..where((s) => s.key.equals(_applying).not())).go();
    await db.delete(db.syncEntries).go();
  });

  /// [unlink], unless another tab has linked another account than [accountId].
  Future<void> unlinkFrom(String accountId) => db.transaction(() async {
    if (await account() == accountId) await unlink();
  });

  /// The link and everything noted for it, to be [putBack] after an [unlink].
  Future<SyncNotes> notes() => db.transaction(
    () async => (
      state: await (db.select(
        db.syncState,
      )..where((s) => s.key.equals(_applying).not())).get(),
      entries: await db.select(db.syncEntries).get(),
    ),
  );

  /// Links this device again as it was at [notes], the count of its changes
  /// included. The records have to be those of then by now: they are written
  /// before this, while nothing is linked and so nothing is noted. Only without
  /// an account.
  Future<void> putBack(SyncNotes notes) => db.transaction(() async {
    if (await account() != null) throw StateError('Linked by now.');
    await unlink();
    await db.batch((batch) {
      batch
        ..insertAll(db.syncState, notes.state)
        ..insertAll(db.syncEntries, notes.entries);
    });
  });

  /// What this device calls itself to the server. Made once per link, and by
  /// [renewDevice].
  Future<String> device() => db.transaction(() async {
    if ((await whereAt()).device case final device?) return device;
    final device = newId();
    await _write(_device, device);
    return device;
  });

  /// Gives this device another name, for when its user signs in again: a
  /// database copied from another device came with the name of that one, and the
  /// server would take the changes of both for those of one.
  ///
  /// The rest stays, the count of the changes too. So what waits is still
  /// earlier than what comes after it. Does nothing without an account.
  Future<void> renewDevice() => db.transaction(() async {
    if (await account() != null) await _write(_device, newId());
  });

  /// The set the records here belong to; 0 before the first one.
  Future<int> epoch() async => (await whereAt()).epoch;

  /// The last number read from the account.
  Future<int> cursor() async => (await whereAt()).cursor;

  Future<SyncPlace> whereAt() async {
    final rows = await db.select(db.syncState).get();
    final state = {for (final row in rows) row.key: row.value};
    return (
      device: state[_device],
      epoch: int.parse(state[_epoch] ?? '0'),
      cursor: int.parse(state[_cursor] ?? '0'),
      again: state[_again],
    );
  }

  /// Notes how far this device has read.
  Future<void> place({int? epoch, int? cursor}) => db.transaction(() async {
    if (epoch != null) await _write(_epoch, '$epoch');
    if (cursor != null) await _write(_cursor, '$cursor');
  });

  /// Asks for the account to be read from the start, or notes that it was.
  /// Stored, so that neither a crash nor a lost connection forgets it.
  Future<void> readAgain(bool needed) async {
    if (needed) return _write(_again, newId());
    await (db.delete(db.syncState)..where((s) => s.key.equals(_again))).go();
  }

  /// When the last complete sync ended, or null before the first.
  Future<DateTime?> lastSync() async {
    final row = await (db.select(
      db.syncState,
    )..where((s) => s.key.equals(_lastSync))).getSingleOrNull();
    if (row == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(int.parse(row.value));
  }

  Future<void> synced() =>
      _write(_lastSync, '${db.now().millisecondsSinceEpoch}');

  Future<void> _write(String key, String value) => db
      .into(db.syncState)
      .insertOnConflictUpdate(
        SyncStateCompanion.insert(key: key, value: value),
      );

  /// The records changed here and not sent yet.
  Future<List<SyncEntry>> waiting() =>
      (db.select(db.syncEntries)..where((e) => e.waiting.equals(true))).get();

  /// Notes that the account has [pushed] under number [no]. A record changed
  /// since it was read goes on waiting. The number never goes back: another
  /// tab may have read a later version meanwhile.
  ///
  /// Returns whether this device had read as far as [no] without the record.
  Future<bool> sent(SyncEntry pushed, {required int no}) =>
      db.transaction(() async {
        // As it is now: another tab may have sent the same change meanwhile.
        final entry =
            await (db.select(db.syncEntries)..where(
                  (e) =>
                      e.kind.equals(pushed.kind) &
                      e.recordId.equals(pushed.recordId),
                ))
                .getSingleOrNull();
        final readPast = await cursor() >= no && (entry?.serverNo ?? 0) < no;
        await db.customUpdate(
          'UPDATE sync_entries SET server_no = MAX(COALESCE(server_no, 0), ?), '
          'waiting = CASE WHEN version = ? THEN 0 ELSE waiting END '
          'WHERE kind = ? AND record_id = ?',
          variables: [
            Variable(no),
            Variable(pushed.version),
            Variable(pushed.kind),
            Variable(pushed.recordId),
          ],
          updates: {db.syncEntries},
        );
        return readPast;
      });

  /// Marks what this device wrote for a rule and has yet to send, as the rule
  /// goes out: from then on the account's version of it may say that these dates
  /// are written. Should another device change the rule next, they are not to be
  /// taken for ones the rule never wrote. The mark is version 0, which no change
  /// has.
  ///
  /// Not when the server accepts the rule, as that reply can be lost. If the
  /// rule never got there, or lost, a date of a pause may come back instead: the
  /// user sees that one, but not a rent that is missing.
  Future<void> vouchFor(String ruleId) => db.customUpdate(
    'UPDATE sync_entries SET version = 0 '
    "WHERE kind = 'movements' AND waiting = 1 AND server_no IS NULL "
    'AND record_id IN '
    '(SELECT id FROM movements WHERE rule_id = ? AND generated = 1)',
    variables: [Variable(ruleId)],
    updates: {db.syncEntries},
  );

  /// Gives up [pushed], which lost to the account's version. Returns whether
  /// that version may be written: not when the record changed again since.
  Future<bool> lost(SyncEntry pushed) async {
    final entry = db.update(db.syncEntries)
      ..where(
        (e) =>
            e.kind.equals(pushed.kind) &
            e.recordId.equals(pushed.recordId) &
            e.waiting.equals(true) &
            e.version.equals(pushed.version),
      );
    return await entry.write(
          const SyncEntriesCompanion(waiting: Value(false)),
        ) >
        0;
  }

  /// Forgets an entry whose record is no longer here.
  Future<void> drop(SyncEntry entry) =>
      (db.delete(db.syncEntries)..where(
            (e) =>
                e.kind.equals(entry.kind) & e.recordId.equals(entry.recordId),
          ))
          .go();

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

  /// Grows with every change that waits, one to a record already waiting
  /// included, which [watchWaiting] does not show. Sending lowers it.
  Stream<int> watchChanges() => db
      .customSelect(
        'SELECT COALESCE(SUM(version), 0) AS n FROM sync_entries '
        'WHERE waiting = 1',
        readsFrom: {db.syncEntries, ...db.dataTables},
      )
      .watchSingle()
      .map((row) => row.read<int>('n'));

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
