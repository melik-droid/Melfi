import 'package:drift/drift.dart';

import '../db/change_tracking.dart';
import '../db/database.dart';
import '../db/seed.dart';
import '../repos/auto_backups_repo.dart';
import 'generated.dart';
import 'record_applier.dart';
import 'record_codec.dart';
import 'sync_server.dart';
import 'sync_store.dart';

/// How many records one push carries at most.
const _batchSize = 200;

/// Points at records, and so leaves with them, though it never travels.
const _noticesSent = 'budget_notices_sent';

typedef _Key = (String kind, String id);

/// What one push carries, all read in one transaction: the data and the
/// version in its entry belong together.
typedef _Batch = ({
  int epoch,
  List<SyncEntry> entries,
  List<OutgoingRecord> records,
});

/// What a pull read from the server.
typedef _Pages = ({int epoch, List<ServerRecord> records, int cursor});

/// The account was unlinked, or another one linked, while the engine ran.
class _LinkEnded implements Exception {
  const _LinkEnded();
}

/// Brings this device and its account to the same records.
///
/// The user goes on typing meanwhile, and another tab may run its own engine
/// on this database. So nothing read before a call to the server is trusted
/// after it: every step that writes looks again, in the same transaction.
class SyncEngine {
  SyncEngine({
    required this.db,
    required SyncStore store,
    required this.server,
    required this.backups,
    required this.onReplaced,
  }) : _store = store,
       _codec = RecordCodec(db),
       _applier = RecordApplier(db, store);

  final AppDatabase db;
  final SyncServer server;
  final AutoBackupsRepo backups;

  /// Called after another set took the place of this device's records. The run
  /// waits for it, so it must not wait for a run.
  final Future<void> Function() onReplaced;

  final SyncStore _store;
  final RecordCodec _codec;
  final RecordApplier _applier;

  Future<bool>? _running, _pulling;

  /// Records changed and no run has told yet. It outlives a run that fails, so
  /// that the next one tells, and a pull, whose caller may not listen.
  var _changed = false;

  /// Push the user's changes, pull, settle, push the rest. Calls made during a
  /// run share it. Returns whether this device's records changed, in this run
  /// or in a pull or a failed run before it.
  ///
  /// Throws a [SyncException]. What waited then goes on waiting.
  Future<bool> run() {
    final pulling = _pulling;
    return _running ??= _linked((device) async {
      // A pull alone sends nothing, so it cannot stand in for a run.
      await pulling?.then<void>((_) {}, onError: (_) {});
      await _run(device);
    }).then((_) => takeChanges()).whenComplete(() => _running = null);
  }

  /// Whether records changed and no [run] has told yet; asking counts as told.
  /// For after a run that failed, which may have written first.
  bool takeChanges() {
    final changed = _changed;
    _changed = false;
    return changed;
  }

  /// Only the pull and the settling, for the start of the app.
  Future<bool> pull() =>
      _running ??
      (_pulling ??= _linked(_pull).whenComplete(() => _pulling = null));

  /// Runs [sync] for the linked account, if there is one.
  Future<bool> _linked(Future<void> Function(String device) sync) async {
    final device = await db.transaction(
      () async => await _store.account() == null ? null : _store.device(),
    );
    if (device == null) return false;
    try {
      await sync(device);
    } on _LinkEnded {
      // Nothing left to do for that account.
    }
    return _changed;
  }

  Future<void> _run(String device) async {
    var fits = true;
    try {
      fits = await _push(device);
    } on EpochChanged {
      // The pull finds the new set.
    }
    final checked = await _pull(device);
    if (fits) {
      try {
        fits = await _push(device, checked: checked);
      } on EpochChanged {
        await _pull(device);
      }
    }
    // A version that won over one just pushed may have brought a parent back.
    if ((await _place(device)).again != null) await _pull(device);
    if (!fits) throw const SyncAccountFull();
    await db.transaction(() async {
      await _place(device);
      await _store.synced();
    });
  }

  /// Where this device stands with the account it had when the run began.
  Future<SyncPlace> _place(String device) async {
    final place = await _store.whereAt();
    if (place.device != device) throw const _LinkEnded();
    return place;
  }

  // Push

  /// Sends what waits, parents before children. Of the records a rule wrote
  /// only those in [checked] go: a pull has compared them with their rule.
  ///
  /// Returns false when the account refused one. Nothing is sent after it,
  /// since it could be the parent of what follows.
  Future<bool> _push(String device, {Set<String> checked = const {}}) async {
    // Each goes once. One changed during its push waits for the next.
    final tried = <_Key>{};
    while (true) {
      final batch = await _nextBatch(device, checked, tried);
      if (batch == null) return true;
      tried.addAll(batch.entries.map(_key));
      final results = await server.push(
        epoch: batch.epoch,
        device: device,
        schema: db.schemaVersion,
        now: db.now(),
        records: batch.records,
      );
      await _note(device, batch, results);
      if (results.any((r) => _refused(r.outcome))) return false;
    }
  }

  /// The next records to send, all of one kind: the server goes on after one
  /// it refuses, so a child must not travel with its parent. What waits is read
  /// anew each time, since the user may have added a parent meanwhile.
  Future<_Batch?> _nextBatch(
    String device,
    Set<String> checked,
    Set<_Key> tried,
  ) => db.transaction(() async {
    final place = await _place(device);
    final unchecked = (await _generatedWaiting()).difference(checked);
    final waiting = [
      for (final entry in await _store.waiting())
        if (!tried.contains(_key(entry)) &&
            !(_isMovement(entry) && unchecked.contains(entry.recordId)))
          entry,
    ];
    for (final kind in syncOrder) {
      final entries = <SyncEntry>[];
      final records = <OutgoingRecord>[];
      for (final entry in waiting.where((e) => e.kind == kind)) {
        final data = await _codec.read(kind, entry.recordId);
        if (data == null) {
          await _store.drop(entry);
          continue;
        }
        entries.add(entry);
        records.add(
          OutgoingRecord(
            kind: kind,
            id: entry.recordId,
            data: data,
            changedAt: entry.changedAt,
            baseNo: entry.serverNo,
          ),
        );
        if (records.length == _batchSize) break;
      }
      if (records.isNotEmpty) {
        return (epoch: place.epoch, entries: entries, records: records);
      }
    }
    return null;
  });

  /// Notes what the server answered to [batch].
  Future<void> _note(String device, _Batch batch, List<PushResult> results) =>
      _writing(() async {
        // Another tab took over a new set: these numbers mean nothing in it.
        if ((await _place(device)).epoch != batch.epoch) return;
        final winners = <ServerRecord>[];
        for (final (i, result) in results.indexed) {
          final entry = batch.entries[i];
          switch (result.outcome) {
            case PushOutcome.accepted:
              await _store.sent(entry, no: result.no!);
            case PushOutcome.lost:
              if (await _store.lost(entry)) winners.add(result.current!);
            case PushOutcome.tooLarge || PushOutcome.full:
              break;
          }
        }
        if (winners.isEmpty) return;
        try {
          if (await _take(winners)) await _store.readAgain(true);
        } on SyncServerFailure {
          // One may need a parent that no pull has brought yet. They no longer
          // wait, so reading from the start writes them, parents and all.
          await _store.readAgain(true);
        }
      });

  // Pull

  /// Brings in what is new, or the whole account when that is asked for.
  /// Returns the records rules wrote here that may now be sent.
  Future<Set<String>> _pull(String device) async {
    while (true) {
      final place = await _place(device);
      final again = place.again != null;
      final pages = await _collect(place.epoch, again ? 0 : place.cursor);
      if (pages.epoch != place.epoch) {
        if (!await _takeOver(device, place, pages)) continue;
        await onReplaced();
        return const {};
      }
      try {
        final checked = await _settle(device, place, pages);
        if (checked != null) return checked;
      } on SyncServerFailure {
        // Something may be missing here that only the whole account has.
        if (again) rethrow;
        await _askAgain(device);
      }
    }
  }

  /// All pages after [after]; from the start if the account is not at [epoch]
  /// any more, since the numbers of another set say nothing.
  Future<_Pages> _collect(int epoch, int after) async {
    final records = <ServerRecord>[];
    var set = epoch;
    var cursor = after;
    while (true) {
      final page = await server.pull(schema: db.schemaVersion, after: cursor);
      // An account without a set must not empty the device.
      if (page.epoch == 0) throw const SyncServerFailure();
      if (page.epoch != set) {
        set = page.epoch;
        records.clear();
        if (cursor > 0) {
          cursor = 0;
          continue;
        }
      }
      records.addAll(page.records);
      cursor = page.cursor;
      if (!page.more) return (epoch: set, records: records, cursor: cursor);
    }
  }

  /// Writes [pages] and moves on. Returns the generated records that stay, or
  /// null when the account has to be read once more.
  Future<Set<String>?> _settle(String device, SyncPlace place, _Pages pages) =>
      _writing(() async {
        if (await _place(device) != place) return null;
        final whole = place.again != null;
        final parentReturned = await _take(pages.records, again: whole);
        await _store.place(cursor: pages.cursor);
        if (whole) {
          // It has just been read from the start, returned parents included.
          await _store.readAgain(false);
        } else if (parentReturned) {
          await _store.readAgain(true);
          return null;
        }
        return _generatedWaiting();
      });

  Future<void> _askAgain(String device) => db.transaction(() async {
    await _place(device);
    await _store.readAgain(true);
  });

  /// Puts the account's new set in place of everything here, waiting changes
  /// included; a backup keeps them. Returns false, with nothing done, when
  /// another tab was faster.
  Future<bool> _takeOver(String device, SyncPlace place, _Pages set) async {
    try {
      return await _writing(() async {
        if (await _place(device) != place) return false;
        await backups.save('account_replaced');
        await _store.applying(() async {
          await _empty();
          await _take(set.records);
          await _checkUsable();
        });
        await _store.place(epoch: set.epoch, cursor: set.cursor);
        await _store.readAgain(false);
        return true;
      });
    } on SyncException {
      rethrow;
    } on _LinkEnded {
      rethrow;
    } catch (_) {
      // The cause may quote records, so it stays here.
      throw const SyncServerFailure();
    }
  }

  /// Removes every record, and what is noted about them.
  Future<void> _empty() async {
    // Parents go before their children. Checked when the transaction ends.
    await db.customStatement('PRAGMA defer_foreign_keys = ON');
    for (final table in db.dataTables) {
      if (table == db.settings) continue;
      await db.customStatement('DELETE FROM "${table.actualTableName}"');
    }
    await (db.delete(
      db.settings,
    )..where((s) => s.key.isIn([...syncedSettings, _noticesSent]))).go();
    await db.delete(db.syncEntries).go();
  }

  /// The app cannot work without the cash account and both "Diğer".
  Future<void> _checkUsable() async {
    final cash =
        await (db.select(db.accounts)..where(
              (a) =>
                  a.id.equals(cashAccountId) &
                  a.kind.equals('cash') &
                  a.deletedAt.isNull(),
            ))
            .get();
    final fallbacks = await (db.select(
      db.categories,
    )..where((c) => c.isFallback.equals(true) & c.deletedAt.isNull())).get();
    final kinds = {for (final c in fallbacks) c.kind};
    if (cash.isEmpty || !kinds.containsAll(['expense', 'income'])) {
      throw const SyncServerFailure();
    }
  }

  // Writing

  /// Whether the last [_take] wrote rows that Drift's watchers do not know of.
  var _untold = false;

  /// Runs [change] in one transaction, then tells the watchers.
  Future<T> _writing<T>(Future<T> Function() change) async {
    _untold = false;
    final result = await db.transaction(change);
    if (_untold) {
      _changed = true;
      db.markTablesUpdated([...db.dataTables, db.syncEntries]);
    }
    return result;
  }

  /// Applies [records] and withdraws what their rules no longer write. Returns
  /// whether a parent came back, so that the account has to be read again.
  Future<bool> _take(List<ServerRecord> records, {bool again = false}) =>
      _store.applying(() async {
        final before = await _rowsWritten();
        final (:parentReturned, :rules) = await _applier.apply(
          records,
          again: again,
        );
        await withdrawGenerated(db, _store, rules: rules);
        if (await _rowsWritten() != before) _untold = true;
        return parentReturned;
      });

  /// Counted by SQLite: a pull mostly brings back what this device sent, and
  /// then nothing is written.
  Future<int> _rowsWritten() => db
      .customSelect('SELECT total_changes() AS n')
      .map((row) => row.read<int>('n'))
      .getSingle();

  /// The ids of the records rules wrote here that wait.
  Future<Set<String>> _generatedWaiting() async {
    final ids = await db
        .customSelect(
          'SELECT m.id FROM movements m JOIN sync_entries e '
          "ON e.kind = 'movements' AND e.record_id = m.id "
          'WHERE m.generated = 1 AND e.waiting = 1',
        )
        .map((row) => row.read<String>('id'))
        .get();
    return ids.toSet();
  }

  bool _isMovement(SyncEntry entry) =>
      entry.kind == db.movements.actualTableName;
}

_Key _key(SyncEntry entry) => (entry.kind, entry.recordId);

bool _refused(PushOutcome outcome) =>
    outcome == PushOutcome.tooLarge || outcome == PushOutcome.full;
