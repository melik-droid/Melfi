import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';

import '../db/change_tracking.dart';
import '../db/converters.dart';
import '../db/database.dart';
import '../db/seed.dart';
import '../db/stored_rows.dart';
import '../db/tables.dart';
import '../repos/auto_backups_repo.dart';
import 'account_set.dart';
import 'record_applier.dart';
import 'record_codec.dart';
import 'sync_engine.dart';
import 'sync_server.dart';
import 'sync_store.dart';

/// How many records one part of a new set carries at most.
const _partSize = 200;

/// How often a replacement is tried while other devices keep writing.
const _tries = 3;

/// The links that a live record keeps when what it points at is deleted in the
/// app: a cancelled rent does not undo last month's.
const _outlived = {
  ('movements', 'rule_id'),
  ('movements', 'loan_id'),
  ('movements', 'personal_debt_id'),
  ('set_asides', 'goal_id'),
  ('set_asides', 'transfer_id'),
  ('wish_items', 'movement_id'),
  ('wish_items', 'purchase_id'),
};

typedef _Record = ({
  String kind,
  String id,
  int changedAt,
  Map<String, Object?> data,
});

/// What the device or the account holds, for the user to choose by.
class SideSummary {
  const SideSummary({
    required this.records,
    required this.latest,
    required this.own,
  });

  /// The user's live records. What every new device starts with, and settings,
  /// do not count.
  final int records;

  /// When the last of [records] was changed, or null without any.
  final DateTime? latest;

  /// Whether there is anything of the user's to lose.
  final bool own;
}

enum LinkChoice { none, ask }

class AccountComparison {
  const AccountComparison({
    required this.device,
    required this.account,
    required this.choice,
    required this.keepDevice,
    required this.userId,
    required this.linked,
    required this.set,
  });

  final SideSummary device, account;

  /// `ask` when both sides are the user's own, and also for an account without
  /// records when the device is linked to another one: what is here may be
  /// somebody else's, and does not go there unasked.
  final LinkChoice choice;

  /// What [AccountSwitch.link] takes when there is nothing to ask.
  final bool keepDevice;

  /// Whose account this is.
  final String userId;

  /// The account this device was linked to, or null.
  final String? linked;

  /// The account's records, for [AccountSwitch.link].
  final AccountSet set;
}

/// Whose list a version comes from. One that stays on the screen must not get
/// into another account.
final _accountOf = Expando<String>();

/// What happens around the engine: linking this device to an account, putting
/// another set in place of all its records, and bringing an old version back.
///
/// Each step leaves the old records or the new ones, never a mix, and a backup
/// of what went away.
///
/// Another tab can sign in to another account at any time. So whose the session
/// is, and which account is linked, is looked at again wherever records are
/// read to be sent or written: see [SyncServer.userId].
class AccountSwitch {
  AccountSwitch({
    required this.db,
    required this.store,
    required this.server,
    required this.backups,
    required this.engine,
    required this.onReplaced,
    required this.language,
  }) : _codec = RecordCodec(db),
       _applier = RecordApplier(db, store),
       _placer = SetPlacer(db, store);

  final AppDatabase db;
  final SyncStore store;
  final SyncServer server;
  final AutoBackupsRepo backups;
  final SyncEngine engine;

  /// Called after another set took the place of a linked device's records, as
  /// the engine does when it is the one to put it there.
  final Future<void> Function() onReplaced;

  /// The code of the language the names of a fresh set are in.
  final String Function() language;

  final RecordCodec _codec;
  final RecordApplier _applier;
  final SetPlacer _placer;

  // Linking

  /// Downloads the account's records and compares; changes nothing.
  Future<AccountComparison> compare({
    void Function(int count, int? total)? onProgress,
  }) async {
    final userId = server.userId;
    if (userId == null) throw const SyncSignedOut();
    final linked = await store.account();
    final set = await _collect(userId, onProgress);
    final account = _summary([
      for (final r in set.records)
        (kind: r.kind, id: r.id, changedAt: r.changedAt, data: r.data),
    ]);
    final device = _summary(await _codec.readAll());
    final elsewhere = linked != null && linked != userId;
    return AccountComparison(
      device: device,
      account: account,
      choice: device.own && (account.own || elsewhere)
          ? LinkChoice.ask
          : LinkChoice.none,
      // Without records of its own, a device of another account still has the
      // deleted ones, which are not for this one either.
      keepDevice: device.own || (set.epoch == 0 && !elsewhere),
      userId: userId,
      linked: linked,
      set: set,
    );
  }

  /// Keeps one side and links the device. The other side becomes an automatic
  /// backup first (reasons `kept_device`, `kept_account`).
  ///
  /// With the [comparison] the user chose by, the account's records are not
  /// read again to be kept. What the account got since comes with the next run,
  /// and what was typed here since is in the backup. To keep the device's, both
  /// sides are read as they are now.
  ///
  /// An account without a set is kept by starting both sides afresh, as a first
  /// launch does.
  ///
  /// [goOn] is asked right before the step that cannot be taken back. With
  /// false it ends there, as [SyncSignedOut]; after true it has to be waited
  /// for. It is asked again when that step was refused and is tried once more.
  ///
  /// Throws a [SyncException] with the device as it was.
  Future<void> link(
    String accountId, {
    required bool keepDevice,
    AccountComparison? comparison,
    bool Function() goOn = _always,
  }) async {
    // The choice was about another account.
    if (comparison != null && comparison.userId != accountId) {
      throw const SyncSignedOut();
    }
    final before = comparison == null
        ? await store.account()
        : comparison.linked;
    if (keepDevice) {
      await _startingOver(() => _linkWithOwn(accountId, before, goOn));
    } else {
      await _startingOver(
        () => _linkWithTheirs(accountId, before, comparison?.set, goOn),
      );
    }
  }

  static bool _always() => true;

  /// Throws unless the session is still [accountId]'s and the records here are
  /// still those of a device linked to [before]. Returns whether another tab
  /// has linked [accountId] since.
  Future<bool> _linkedSince(String accountId, String? before) async {
    server.mustBeOf(accountId);
    final linked = await store.account();
    if (linked == null || linked == before) return false;
    if (linked == accountId) return true;
    // It took a third account over: what is here now belongs to that one.
    throw const SyncSignedOut();
  }

  Future<void> _linkWithTheirs(
    String accountId,
    String? before,
    AccountSet? known,
    bool Function() goOn,
  ) async {
    // Without a set then, it may have one by now.
    final set = known == null || known.epoch == 0
        ? await _collect(accountId)
        : known;
    if (set.epoch == 0) return _linkAfresh(accountId, before, goOn);
    await _takeSet(accountId, before, set, goOn: goOn);
  }

  /// Puts [set] in place of the records here, which go into a backup, and links
  /// the device. [device] is what it already called itself to the server.
  Future<void> _takeSet(
    String accountId,
    String? before,
    AccountSet set, {
    String? device,
    bool Function() goOn = _always,
  }) async {
    final placed = await _writing(() async {
      // Its engine is ahead of this set, and changes may wait already.
      if (await _linkedSince(accountId, before)) return false;
      if (!goOn()) throw const SyncSignedOut();
      await backups.save('kept_account');
      await store.link(accountId, device: device);
      await store.device();
      await _placer.put(set);
      return true;
    });
    if (placed) await onReplaced();
  }

  /// Gives the account the set of a first launch, and this device the same.
  Future<void> _linkAfresh(
    String accountId,
    String? before,
    bool Function() goOn,
  ) async {
    final records = await _rolledBack(() async {
      await _linkedSince(accountId, before);
      return store.applying(() async {
        await backups.backup.wipe(language: language());
        final records = await _codec.readAll();
        await _tryOut(records);
        return records;
      });
    });
    final device = newId();
    // Refused if another device has filled the account by now; its set is taken
    // then.
    final replacement = await _upload(
      accountId,
      records,
      epoch: 0,
      lastNo: 0,
      device: device,
    );
    if (!goOn()) throw const SyncSignedOut();
    await _commit(accountId, replacement, records.length);
    await _takeSet(
      accountId,
      before,
      _asSet(records, epoch: replacement),
      device: device,
    );
  }

  Future<void> _linkWithOwn(
    String accountId,
    String? before,
    bool Function() goOn,
  ) async {
    final theirs = await _collect(accountId);
    final replaced = theirs.epoch == 0
        ? null
        : await _rolledBack(() async {
            await _placer.put(theirs);
            return backups.backup.export();
          });
    final records = await _rolledBack(() async {
      await _linkedSince(accountId, before);
      final records = await _codec.readAll();
      await _tryOut(records);
      return records;
    });
    final device = newId();
    final replacement = await _upload(
      accountId,
      records,
      epoch: theirs.epoch,
      lastNo: theirs.cursor,
      device: device,
    );
    if (!goOn()) throw const SyncSignedOut();
    // Before the commit, which is what makes it go away.
    final backup = replaced == null
        ? null
        : await backups.save('kept_device', content: replaced);
    await _commit(
      accountId,
      replacement,
      records.length,
      refused: () async {
        if (backup != null) await backups.remove(backup);
      },
    );
    await _writing(() async {
      // Another tab linked it, and its engine has taken the set over.
      if (await store.account() == accountId &&
          await store.epoch() == replacement) {
        return;
      }
      await _linkedSince(accountId, before);
      final entries = await _entriesSince(records);
      await store.unlink();
      await store.link(accountId, device: device);
      await store.place(epoch: replacement, cursor: records.length);
      await db.batch((batch) => batch.insertAll(db.syncEntries, entries));
    });
  }

  /// What sync has to know of the records here, after [sent] became the
  /// account's. Nothing was noted before the link, so what differs by now was
  /// changed meanwhile, and waits.
  Future<List<SyncEntriesCompanion>> _entriesSince(List<_Record> sent) async {
    final before = {
      for (final (i, r) in sent.indexed)
        (r.kind, r.id): (no: i + 1, content: _content(r.data)),
    };
    final entries = <SyncEntriesCompanion>[];
    for (final r in await _codec.readAll()) {
      final known = before.remove((r.kind, r.id));
      entries.add(
        SyncEntriesCompanion.insert(
          kind: r.kind,
          recordId: r.id,
          serverNo: Value(known?.no),
          waiting: known?.content != _content(r.data),
          changedAt: r.changedAt,
        ),
      );
    }
    for (final MapEntry(key: (kind, id), value: known) in before.entries) {
      // Records are only ever marked as deleted: these were all replaced, by a
      // wipe in another tab, so what was sent is not this device's set.
      if (kind != db.settings.actualTableName) throw const AccountChanged();
      entries.add(
        SyncEntriesCompanion.insert(
          kind: kind,
          recordId: id,
          serverNo: Value(known.no),
          waiting: true,
          changedAt: db.now().millisecondsSinceEpoch,
        ),
      );
    }
    return entries;
  }

  // Replacing everything

  /// Runs [change] (wipe or restore) for the whole account. Throws
  /// [SyncOffline] without a connection, and [SyncSignedOut] without a session
  /// of the linked account.
  ///
  /// [change] may only touch the database: it runs at least twice, and first
  /// in a transaction that is rolled back, to know the new records before the
  /// account gets them. Its exceptions come through, with nothing changed.
  /// Without an account it runs once, on this device alone.
  ///
  /// After [SyncOffline] during the very last call the account may have the new
  /// set all the same. Then the next run brings it here, with a backup.
  Future<void> replaceEverything(Future<void> Function() change) async {
    final account = await db.transaction(() async {
      final account = await store.account();
      if (account == null) {
        await change();
      } else {
        server.mustBeOf(account);
      }
      return account;
    });
    if (account == null) return;
    await _startingOver(() => _replaceAccount(account, change));
  }

  Future<void> _replaceAccount(
    String account,
    Future<void> Function() change,
  ) async {
    try {
      await engine.run();
    } on SyncAccountFull {
      // It pulled all the same, and fewer records may be the way out.
    }
    // The run sent its last records after it had pulled.
    await engine.pull();

    final (:place, :records) = await _rolledBack(() async {
      if (await store.account() != account) throw _unlinked();
      server.mustBeOf(account);
      final place = await store.whereAt();
      // Something of the account is not here yet, so no backup would hold it.
      if (place.again != null) throw const AccountChanged();
      return store.applying(() async {
        await change();
        final records = await _codec.readAll();
        await _tryOut(records);
        return (place: place, records: records);
      });
    });
    final replacement = await _upload(
      account,
      records,
      epoch: place.epoch,
      lastNo: place.cursor,
      device: place.device!,
    );
    await _commit(account, replacement, records.length);

    // The account has the new set, so this device gets it too, even if its
    // session has just ended: nothing here comes from the server.
    final here = await _writing(() async {
      if (await store.account() != account) throw _unlinked();
      // A run was faster: it has put the new set here, with a backup.
      if (await store.epoch() != place.epoch) return false;
      await backups.save('replaced');
      await store.applying(() async {
        // For the settings that never travel. The records it writes have the
        // time of now; every device has to have those that were sent.
        await change();
        await _placer.put(_asSet(records, epoch: replacement));
      });
      return true;
    });
    if (here) await onReplaced();
  }

  StateError _unlinked() => StateError('The device is not linked any more.');

  // Both

  Future<AccountSet> _collect(
    String user, [
    void Function(int count, int? total)? onProgress,
  ]) => collectAccount(
    server,
    user: user,
    schema: db.schemaVersion,
    onProgress: onProgress,
  );

  /// Runs [attempt] again when the account moved on meanwhile.
  Future<void> _startingOver(Future<void> Function() attempt) async {
    for (var tries = 1; ; tries++) {
      try {
        return await attempt();
      } on AccountChanged {
        if (tries == _tries) rethrow;
      }
    }
  }

  /// Runs [change] and undoes it, for what it returns.
  ///
  /// Watchers read again after it, and find what they had.
  Future<T> _rolledBack<T>(Future<T> Function() change) async {
    late final T result;
    try {
      await db.transaction(() async {
        result = await change();
        throw const _RollBack();
      });
    } on _RollBack {
      return result;
    }
  }

  /// Puts [records] here as another device will. An account must never get a
  /// set that no device can take. For use inside [_rolledBack].
  Future<void> _tryOut(List<_Record> records) =>
      _placer.put(_asSet(records, epoch: 1));

  /// [records] as the account holds them after [_upload].
  AccountSet _asSet(List<_Record> records, {required int epoch}) => (
    epoch: epoch,
    records: [
      for (final (i, r) in records.indexed)
        ServerRecord(
          kind: r.kind,
          id: r.id,
          data: r.data,
          changedAt: r.changedAt,
          no: i + 1,
        ),
    ],
    cursor: records.length,
  );

  /// Sends [records] as a new set for [user]'s account as it was at [epoch] and
  /// [lastNo], numbered from 1. Nobody sees it before [_commit].
  Future<int> _upload(
    String user,
    List<_Record> records, {
    required int epoch,
    required int lastNo,
    required String device,
  }) async {
    final replacement = await server
        .of(user)
        .startReplacement(
          epoch: epoch,
          lastNo: lastNo,
          schema: db.schemaVersion,
        );
    for (var start = 0, end = 0; start < records.length; start = end) {
      var bytes = 0;
      do {
        bytes += bytesOf(records[end++].data);
      } while (end < min(start + _partSize, records.length) &&
          bytes + bytesOf(records[end].data) <= callBytes);
      await server
          .of(user)
          .addToReplacement(
            replacement: replacement,
            device: device,
            now: db.now(),
            firstNo: start + 1,
            records: [
              for (final r in records.sublist(start, end))
                OutgoingRecord(
                  kind: r.kind,
                  id: r.id,
                  data: r.data,
                  changedAt: r.changedAt,
                  // Every change made from here on comes after the set.
                  version: 0,
                ),
            ],
          );
    }
    return replacement;
  }

  /// Makes [replacement] the set of [user]'s account. [refused] runs when it
  /// surely did not become that.
  Future<void> _commit(
    String user,
    int replacement,
    int count, {
    Future<void> Function()? refused,
  }) async {
    Future<void> commit() async => server
        .of(user)
        .commitReplacement(replacement: replacement, count: count);
    try {
      await commit();
    } on AccountChanged {
      await refused?.call();
      rethrow;
    } on SyncSignedOut {
      await refused?.call();
      rethrow;
    } on SyncOffline {
      // Perhaps only the reply was lost, and then this one changes nothing.
      await commit();
    }
  }

  /// Runs [change] in one transaction, then tells the watchers.
  Future<T> _writing<T>(Future<T> Function() change) async {
    final T result;
    try {
      result = await db.transaction(change);
    } on SyncException {
      rethrow;
    } on StateError {
      rethrow;
    } catch (_) {
      // The cause may quote records, so it stays here.
      throw const SyncServerFailure();
    }
    _tellWatchers();
    return result;
  }

  void _tellWatchers() =>
      db.markTablesUpdated([...db.dataTables, db.syncEntries]);

  // Bringing back

  /// The versions that lost a conflict in the linked account, the latest first.
  /// Throws [SyncSignedOut] without a session of that account.
  Future<List<OverwrittenVersion>> overwritten() async {
    final account = await store.account();
    if (account == null) throw const SyncSignedOut();
    final versions = await server.of(account).overwritten();
    for (final version in versions) {
      _accountOf[version] = account;
    }
    return [...versions]..sort((a, b) => b.lostAt.compareTo(a.lostAt));
  }

  /// What the record of [version] says on this device now, or the version that
  /// won where it is not here yet. It is `back` when it says what [version]
  /// does, so that bringing that one back would change nothing: the server goes
  /// on listing a version that was brought back, here or on another device.
  Future<({Map<String, Object?> record, bool back})> now(
    OverwrittenVersion version,
  ) async {
    final OverwrittenVersion(:kind, recordId: id, :data, :winner) = version;
    final record = syncOrder.contains(kind)
        ? await _codec.read(kind, id)
        : null;
    if (record == null) return (record: winner, back: false);
    // An older or a newer app has other columns.
    final shared = record.keys.where(data.containsKey);
    return (
      record: record,
      back:
          record.isEmpty == data.isEmpty &&
          _content({for (final key in shared) key: record[key]}) ==
              _content({for (final key in shared) key: data[key]}),
    );
  }

  /// Writes the old version as a change made now. Throws [StateError], with
  /// nothing changed, when what it points at is gone, another record has taken
  /// its name or date, or the device is not linked to its account any more.
  Future<void> bringBack(OverwrittenVersion version) async {
    try {
      await db.transaction(() => _bringBack(version));
    } catch (_) {
      // The cause may quote the record, so it stays here.
      throw StateError('This version cannot be brought back.');
    }
    _tellWatchers();
  }

  Future<void> _bringBack(OverwrittenVersion version) async {
    final OverwrittenVersion(:kind, recordId: id) = version;
    // It goes into statements as a table name.
    if (!syncOrder.contains(kind)) throw const FormatException();
    final account = _accountOf[version];
    if (account != null && await store.account() != account) {
      throw const FormatException();
    }
    final table = db.dataTables.firstWhere((t) => t.actualTableName == kind);
    final row = {...version.data, 'updated_at': _seconds(db.now())};

    if (table == db.settings) {
      if (!syncedSettings.contains(id)) throw const FormatException();
      if (version.data.isEmpty) {
        await db.customStatement('DELETE FROM "$kind" WHERE key = ?', [id]);
        return;
      }
      if (row['key'] != id) throw const FormatException();
      await writeStoredRow(db, table, row, replace: true);
      return;
    }

    if (row['id'] != id) throw const FormatException();
    final current = await _row(kind, id);
    if (table == db.movements) row['generated'] = 0;
    if (table == db.recurringRules) {
      row['generated_through'] = _through(row, current);
    }
    final installments = table == db.installmentPurchases
        ? (row.remove(db.movements.actualTableName)! as List<Object?>)
              .cast<Map<String, Object?>>()
        : const <Map<String, Object?>>[];
    await writeStoredRow(db, table, row, replace: true);
    if (table == db.installmentPurchases) {
      await _writeInstallments(id, installments, row['updated_at']);
    }
    await _checkTargets(table, row);
    for (final installment in installments) {
      await _checkTargets(db.movements, installment);
    }

    // What every device does by itself: a category or rule that is deleted
    // again lets go of its records.
    await _applier.apply(const []);
    // One that is live again gets them back, and only the account knows which.
    if ((table == db.categories || table == db.recurringRules) &&
        current?['deleted_at'] != null &&
        row['deleted_at'] == null &&
        await store.account() != null) {
      await store.readAgain(true);
    }
  }

  /// Puts [installments] in place of those the purchase [id] has.
  Future<void> _writeInstallments(
    String id,
    List<Map<String, Object?>> installments,
    Object? updatedAt,
  ) async {
    await db.customStatement(
      'DELETE FROM "${db.movements.actualTableName}" WHERE purchase_id = ? '
      'AND id NOT IN (SELECT value FROM json_each(?))',
      [
        id,
        jsonEncode([for (final m in installments) m['id']]),
      ],
    );
    for (final installment in installments) {
      if (installment['purchase_id'] != id) throw const FormatException();
      await writeStoredRow(db, db.movements, {
        ...installment,
        'updated_at': updatedAt,
      }, replace: true);
    }
  }

  /// Throws unless every record that [row] points at is there, and live if
  /// [row] is. Those of [_outlived] may be deleted, except for a record that
  /// waits to be confirmed: a deleted rule or loan drops it.
  Future<void> _checkTargets(TableInfo table, Map<String, Object?> row) async {
    final keys = await db
        .customSelect('PRAGMA foreign_key_list("${table.actualTableName}")')
        .get();
    for (final key in keys) {
      final column = key.read<String>('from');
      final id = row[column] as String?;
      if (id == null) continue;
      final target = await _row(key.read<String>('table'), id);
      if (target == null) throw const FormatException();
      final mayBeDeleted =
          row['deleted_at'] != null ||
          (_outlived.contains((table.actualTableName, column)) &&
              row['status'] != 'pending');
      if (target['deleted_at'] != null && !mayBeDeleted) {
        throw const FormatException();
      }
    }
  }

  /// How far the rule [row] has been looked at. Dates this device is done with
  /// stay so, as after an undo; those ahead are open again.
  Object? _through(Map<String, Object?> row, Map<String, Object?>? current) {
    final old = row['generated_through'] as String?;
    final latest = current?['generated_through'] as String?;
    if (latest == null) return old;
    final today = const DateOnlyConverter().toSql(db.now());
    final passed = latest.compareTo(today) > 0 ? today : latest;
    return old == null || old.compareTo(passed) < 0 ? passed : old;
  }

  Future<Map<String, Object?>?> _row(String table, String id) async {
    final row = await db
        .customSelect(
          'SELECT * FROM "$table" WHERE id = ?',
          variables: [Variable<String>(id)],
        )
        .getSingleOrNull();
    return row?.data;
  }
}

class _RollBack implements Exception {
  const _RollBack();
}

int _seconds(DateTime time) => time.millisecondsSinceEpoch ~/ 1000;

/// Fields that say when a row was written or looked at, not what it holds.
const _times = {'updated_at', 'generated_through'};

/// What [data] holds, to be compared. The server gives keys back in an order of
/// its own, those of the installments in a purchase too, so they are sorted.
String _content(Map<String, Object?> data) => jsonEncode(_withoutTimes(data));

Object? _withoutTimes(Object? value) => switch (value) {
  Map() => {
    for (final key in value.keys.cast<String>().toList()..sort())
      if (!_times.contains(key)) key: _withoutTimes(value[key]),
  },
  List() => [for (final item in value) _withoutTimes(item)],
  _ => value,
};

SideSummary _summary(List<_Record> records) {
  // One stored again while the pages were read is there twice, the later
  // version last.
  final latest = {for (final r in records) (r.kind, r.id): r};
  final times = [
    for (final r in latest.values)
      if (_isUsers(r)) r.changedAt,
  ];
  return SideSummary(
    records: times.length,
    latest: times.isEmpty
        ? null
        : DateTime.fromMillisecondsSinceEpoch(times.reduce(max)),
    own: times.isNotEmpty,
  );
}

/// Whether [record] is live and more than what every new device has.
bool _isUsers(_Record record) {
  final (:kind, :id, changedAt: _, :data) = record;
  if (kind == 'settings' || data['deleted_at'] != null) return false;
  if (kind == 'categories') {
    return !starterCategoryIds.contains(id) ||
        data['monthly_limit_kurus'] != null;
  }
  return id != cashAccountId || data['opening_balance_kurus'] != 0;
}
