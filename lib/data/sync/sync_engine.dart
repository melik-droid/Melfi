import 'dart:math';

import '../db/database.dart';
import '../repos/auto_backups_repo.dart';
import 'account_set.dart';
import 'generated.dart';
import 'record_applier.dart';
import 'record_codec.dart';
import 'sync_server.dart';
import 'sync_store.dart';

/// How many records one push carries at most.
const _batchSize = 200;

typedef _Key = (String kind, String id);

/// What one push carries, all read in one transaction: the data and the
/// version in its entry belong together. [cursor] is how far this device had
/// read then.
typedef _Batch = ({
  int epoch,
  int cursor,
  List<SyncEntry> entries,
  List<OutgoingRecord> records,
});

/// What a pull read from the server.
typedef _Pages = AccountSet;

/// Whose records a run is about, and what this device calls itself there. The
/// name is another one after every link.
typedef _Link = ({String account, String device});

/// While the engine ran, the account was unlinked, another one linked, or this
/// device got a new name.
class _LinkEnded implements Exception {
  const _LinkEnded();
}

/// Brings this device and its account to the same records.
///
/// The user goes on typing meanwhile, and another tab may run its own engine
/// on this database. So nothing read before a call to the server is trusted
/// after it: every step that writes looks again, in the same transaction.
///
/// The same goes for the session, which another tab can change. Records are
/// read, sent and written only while it is that of the linked account, or
/// [SyncSignedOut] is thrown.
class SyncEngine {
  SyncEngine({
    required this.db,
    required SyncStore store,
    required this.server,
    required this.backups,
    required this.onReplaced,
    this.onChanged = _nothing,
    this.ready = _atOnce,
  }) : _store = store,
       _codec = RecordCodec(db),
       _applier = RecordApplier(db, store),
       _placer = SetPlacer(db, store);

  final AppDatabase db;
  final SyncServer server;
  final AutoBackupsRepo backups;

  /// Called after another set took the place of this device's records. The run
  /// waits for it, so it must not wait for a run.
  final Future<void> Function() onReplaced;

  /// Called as soon as something from the account was written here. The run may
  /// go on after it, and wait for the server.
  final void Function() onChanged;
  static void _nothing() {}

  /// Waited for before every run: whose session it is has to be known by then.
  /// Must not throw.
  final Future<void> Function() ready;
  static Future<void> _atOnce() => Future.value();

  final SyncStore _store;
  final RecordCodec _codec;
  final RecordApplier _applier;
  final SetPlacer _placer;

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
    return _running ??= _linked((link) async {
      // A pull alone sends nothing, so it cannot stand in for a run.
      await pulling?.then<void>((_) {}, onError: (_) {});
      await _run(link);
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
  Future<bool> _linked(Future<void> Function(_Link link) sync) async {
    await ready();
    String? account;
    while (true) {
      final link = await db.transaction(() async {
        final linked = await _store.account();
        // Nothing left to do for the account it began with.
        if (linked == null || linked != (account ??= linked)) return null;
        server.mustBeOf(linked);
        return (account: linked, device: await _store.device());
      });
      if (link == null) return _changed;
      try {
        await sync(link);
        return _changed;
      } on _LinkEnded {
        // Still linked, but with a new name: once more with that.
      }
    }
  }

  Future<void> _run(_Link link) async {
    var fits = true;
    try {
      fits = await _push(link);
    } on EpochChanged {
      // The pull finds the new set.
    }
    final checked = await _pull(link);
    if (fits) {
      try {
        fits = await _push(link, checked: checked);
      } on EpochChanged {
        await _pull(link);
      }
    }
    // A version that won over one just pushed may have brought a parent back.
    if ((await _place(link)).again != null) await _pull(link);
    if (!fits) throw const SyncAccountFull();
    await db.transaction(() async {
      await _place(link);
      await _store.synced();
    });
  }

  /// Where this device stands with the account it had when the run began.
  /// Throws when that is over, or the session is not that account's any more.
  Future<SyncPlace> _place(_Link link) async {
    final place = await _store.whereAt();
    if (place.device != link.device) throw const _LinkEnded();
    server.mustBeOf(link.account);
    return place;
  }

  // Push

  /// Sends what waits, parents before children. Of the records a rule wrote
  /// only those in [checked] go: a pull has compared them with their rule.
  ///
  /// Returns false when the account refused one. Nothing is sent after it,
  /// since it could be the parent of what follows.
  Future<bool> _push(_Link link, {Set<String> checked = const {}}) async {
    // Each goes once. One changed during its push waits for the next.
    final tried = <_Key>{};
    while (true) {
      final batch = await _nextBatch(link, checked, tried);
      if (batch == null) return true;
      tried.addAll(batch.entries.map(_key));
      final results = await server
          .of(link.account)
          .push(
            epoch: batch.epoch,
            device: link.device,
            schema: db.schemaVersion,
            now: db.now(),
            records: batch.records,
          );
      await _note(link, batch, results);
      if (results.any((r) => _refused(r.outcome))) return false;
    }
  }

  /// The next records to send, all of one kind: the server goes on after one
  /// it refuses, so a child must not travel with its parent. What waits is read
  /// anew each time, since the user may have added a parent meanwhile.
  Future<_Batch?> _nextBatch(
    _Link link,
    Set<String> checked,
    Set<_Key> tried,
  ) => db.transaction(() async {
    final place = await _place(link);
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
      var bytes = 0;
      for (final entry in waiting.where((e) => e.kind == kind)) {
        final data = await _codec.read(kind, entry.recordId);
        if (data == null) {
          await _store.drop(entry);
          continue;
        }
        bytes += bytesOf(data);
        if (records.isNotEmpty && bytes > callBytes) break;
        entries.add(entry);
        records.add(
          OutgoingRecord(
            kind: kind,
            id: entry.recordId,
            data: data,
            changedAt: entry.changedAt,
            version: entry.version,
            baseNo: entry.serverNo,
          ),
        );
        if (records.length == _batchSize) break;
      }
      if (records.isNotEmpty) {
        if (kind == db.recurringRules.actualTableName) {
          for (final entry in entries) {
            await _store.vouchFor(entry.recordId);
          }
        }
        return (
          epoch: place.epoch,
          cursor: place.cursor,
          entries: entries,
          records: records,
        );
      }
    }
    return null;
  });

  /// Notes what the server answered to [batch].
  Future<void> _note(_Link link, _Batch batch, List<PushResult> results) =>
      _writing(() async {
        final place = await _place(link);
        // Another tab took over a new set: these numbers mean nothing in it.
        if (place.epoch != batch.epoch) return;
        final winners = <ServerRecord>[];
        var readPast = false;
        for (final (i, result) in results.indexed) {
          final entry = batch.entries[i];
          switch (result.outcome) {
            case PushOutcome.accepted:
              if (await _store.sent(entry, no: result.no!)) readPast = true;
            case PushOutcome.lost:
              if (!await _store.lost(entry)) break;
              final winner = result.current!;
              winners.add(winner);
              if (place.cursor > max(batch.cursor, winner.no)) readPast = true;
            case PushOutcome.tooLarge || PushOutcome.full:
              break;
          }
        }
        // Another tab has read further meanwhile and left these alone, as they
        // waited. A later version of one, by another device, went by with them.
        if (readPast) await _store.readAgain(true);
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
  Future<Set<String>> _pull(_Link link) async {
    while (true) {
      final place = await _place(link);
      final again = place.again != null;
      final pages = await collectAccount(
        server,
        user: link.account,
        schema: db.schemaVersion,
        epoch: place.epoch,
        after: again ? 0 : place.cursor,
      );
      // An account without a set must not empty the device.
      if (pages.epoch == 0) throw const SyncServerFailure();
      if (pages.epoch != place.epoch) {
        if (!await _takeOver(link, place, pages)) continue;
        await onReplaced();
        return const {};
      }
      try {
        final checked = await _settle(link, place, pages);
        if (checked != null) return checked;
      } on SyncServerFailure {
        // Something may be missing here that only the whole account has.
        if (again) rethrow;
        await _askAgain(link);
      }
    }
  }

  /// Writes [pages] and moves on. Returns the generated records that stay, or
  /// null when the account has to be read once more.
  Future<Set<String>?> _settle(_Link link, SyncPlace place, _Pages pages) =>
      _writing(() async {
        if (await _place(link) != place) return null;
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

  Future<void> _askAgain(_Link link) => db.transaction(() async {
    await _place(link);
    await _store.readAgain(true);
  });

  /// Puts the account's new set in place of everything here, waiting changes
  /// included; a backup keeps them. Returns false, with nothing done, when
  /// another tab was faster.
  Future<bool> _takeOver(_Link link, SyncPlace place, _Pages set) async {
    try {
      return await _writing(() async {
        if (await _place(link) != place) return false;
        await backups.save('account_replaced');
        await _placer.put(set);
        _untold = true;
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

  // Writing

  /// Whether the last step wrote rows that Drift's watchers do not know of.
  var _untold = false;

  /// Runs [change] in one transaction, then tells the watchers.
  Future<T> _writing<T>(Future<T> Function() change) async {
    _untold = false;
    final result = await db.transaction(change);
    if (_untold) {
      _changed = true;
      onChanged();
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
