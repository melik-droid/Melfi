import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../db/providers.dart';
import '../db/tables.dart';
import 'backup_repo.dart';

/// How many automatic backups stay on the device.
const _kept = 3;

/// The copies the app takes by itself, to go back to.
class AutoBackupsRepo {
  AutoBackupsRepo(this.db, this.backup);

  final AppDatabase db;
  final BackupRepo backup;

  /// Newest first by the order of saving: [AutoBackups.createdAt] is in whole
  /// seconds and follows a clock that can be set back.
  OrderingTerm get _newestFirst => OrderingTerm.desc(db.autoBackups.rowId);

  /// Keeps a copy of everything as it is now, drops all but the last [_kept]
  /// and returns the new copy's id. [content] is a file of [BackupRepo.export]
  /// to keep instead.
  Future<String> save(String reason, {Uint8List? content}) =>
      db.transaction(() async {
        final id = newId();
        await db
            .into(db.autoBackups)
            .insert(
              AutoBackupsCompanion.insert(
                id: Value(id),
                createdAt: db.now(),
                reason: reason,
                content: content ?? await backup.export(),
              ),
            );
        final old =
            await (db.selectOnly(db.autoBackups)
                  ..addColumns([db.autoBackups.id])
                  ..orderBy([_newestFirst])
                  ..limit(-1, offset: _kept))
                .map((r) => r.read(db.autoBackups.id)!)
                .get();
        await (db.delete(db.autoBackups)..where((b) => b.id.isIn(old))).go();
        return id;
      });

  /// Drops the copy [id].
  Future<void> remove(String id) =>
      (db.delete(db.autoBackups)..where((b) => b.id.equals(id))).go();

  /// The copies, newest first, for [putBack].
  Future<List<AutoBackup>> all() =>
      (db.select(db.autoBackups)..orderBy([(_) => _newestFirst])).get();

  /// Takes back the [save] that returned [id]: the copies are [before] again,
  /// those it dropped included. Does nothing if another one was saved since.
  Future<void> putBack(String id, List<AutoBackup> before) =>
      db.transaction(() async {
        if ((await all()).firstOrNull?.id != id) return;
        await db.delete(db.autoBackups).go();
        await db.batch(
          (batch) => batch.insertAll(db.autoBackups, before.reversed),
        );
      });

  /// The copies, newest first, without their content.
  Stream<List<({String id, DateTime createdAt, String reason})>> watchAll() {
    final table = db.autoBackups;
    return (db.selectOnly(table)
          ..addColumns([table.id, table.createdAt, table.reason])
          ..orderBy([_newestFirst]))
        .map(
          (r) => (
            id: r.read(table.id)!,
            createdAt: r.read(table.createdAt)!,
            reason: r.read(table.reason)!,
          ),
        )
        .watch();
  }

  /// The file of one copy, as [BackupRepo.restore] takes it. Throws
  /// [StateError] if it is gone.
  Future<Uint8List> read(String id) async {
    final row = await (db.select(
      db.autoBackups,
    )..where((b) => b.id.equals(id))).getSingle();
    return row.content;
  }
}

final autoBackupsRepoProvider = Provider<AutoBackupsRepo>(
  (ref) => AutoBackupsRepo(
    ref.watch(databaseProvider),
    ref.watch(backupRepoProvider),
  ),
);
