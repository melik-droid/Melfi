import 'package:drift/drift.dart';

import '../db/change_tracking.dart';
import '../db/database.dart';
import '../db/seed.dart';
import 'record_applier.dart';
import 'sync_server.dart';
import 'sync_store.dart';

/// Points at records, and so leaves with them, though it never travels.
const _noticesSent = 'budget_notices_sent';

/// Records read from the account, and where that leaves the reader. `epoch` is
/// 0, without records, before the account has a set.
typedef AccountSet = ({int epoch, List<ServerRecord> records, int cursor});

/// All pages of [user]'s account after [after]; from the start if the account
/// is not at [epoch] any more, since the numbers of another set say nothing.
///
/// [onProgress] is told after each page how many records are here, and how many
/// the set had at its first page; null when [after] skipped that. The count can
/// pass it, as records stored meanwhile come too.
///
/// Throws [SyncSignedOut] once the session is another user's: two accounts can
/// be at the same epoch, and their pages would mix.
Future<AccountSet> collectAccount(
  SyncServer server, {
  required String user,
  required int schema,
  int epoch = 0,
  int after = 0,
  void Function(int count, int? total)? onProgress,
}) async {
  final records = <ServerRecord>[];
  var set = epoch;
  var cursor = after;
  int? total;
  while (true) {
    final page = await server.of(user).pull(schema: schema, after: cursor);
    if (page.epoch == 0) {
      return (epoch: 0, records: const <ServerRecord>[], cursor: 0);
    }
    if (page.epoch != set) {
      set = page.epoch;
      records.clear();
      if (cursor > 0) {
        cursor = 0;
        continue;
      }
    }
    records.addAll(page.records);
    total = page.total ?? total;
    onProgress?.call(records.length, total);
    cursor = page.cursor;
    if (!page.more) return (epoch: set, records: records, cursor: cursor);
  }
}

/// Puts a whole set in place of this device's records.
class SetPlacer {
  SetPlacer(this.db, this._store) : _applier = RecordApplier(db, _store);

  final AppDatabase db;
  final SyncStore _store;
  final RecordApplier _applier;

  /// Removes every record here, waiting changes included, writes [set] and
  /// notes how far that is. Settings that never travel stay.
  ///
  /// Works in the caller's transaction, which has to end when this throws.
  /// The caller saves a backup before, and tells Drift's watchers after.
  Future<void> put(AccountSet set) async {
    try {
      await _store.applying(() async {
        await _empty();
        await _applier.apply(set.records);
        await _checkUsable();
      });
      await _store.place(epoch: set.epoch, cursor: set.cursor);
      await _store.readAgain(false);
    } on SyncException {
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
}
