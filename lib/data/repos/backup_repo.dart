import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../db/providers.dart';
import '../db/seed.dart';
import 'wallet_settings.dart';

/// What a readable backup says about itself.
@immutable
class Backup {
  const Backup({
    required this.createdAt,
    required this.movementCount,
    required this.tables,
  });

  final DateTime createdAt;

  /// Records that are there to be seen.
  final int movementCount;

  /// The rows of every table, as stored.
  final Map<String, List<Map<String, Object?>>> tables;
}

enum BackupProblem { notBackup, newer, broken }

/// Why a file cannot be restored. Nothing was changed.
class BackupException implements Exception {
  const BackupException(this.problem);

  final BackupProblem problem;

  @override
  String toString() => 'BackupException(${problem.name})';
}

String backupFileName(DateTime now) =>
    'melfi-yedek-${now.year}-${now.month.toString().padLeft(2, '0')}-'
    '${now.day.toString().padLeft(2, '0')}.json';

const _app = 'melfi';
const _format = 1;

/// Settings that point at records, and so leave with them.
const _recordSettings = [defaultPaymentKey, cardSortKey, 'budget_notices_sent'];

/// Copies the whole database into a file and back, and empties it.
class BackupRepo {
  BackupRepo(this.db);

  final AppDatabase db;

  /// Every row of every table, soft deleted ones included, as UTF-8 JSON.
  Future<Uint8List> export() => db.transaction(() async {
    final tables = <String, Object>{};
    for (final table in db.allTables) {
      final name = table.actualTableName;
      final rows = await db.customSelect('SELECT * FROM "$name"').get();
      tables[name] = [for (final row in rows) row.data];
    }
    return utf8.encode(
      jsonEncode({
        // First, so that even a file cut short names the app.
        'app': _app,
        'format': _format,
        'schema': db.schemaVersion,
        'createdAt': db.now().toIso8601String(),
        'tables': tables,
      }),
    );
  });

  /// Reads a backup file, or says why it cannot be used.
  Backup parse(Uint8List bytes) {
    const notBackup = BackupException(BackupProblem.notBackup);
    const newer = BackupException(BackupProblem.newer);
    const broken = BackupException(BackupProblem.broken);

    final Object? json;
    try {
      json = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      final start = utf8.decode(bytes.take(32).toList(), allowMalformed: true);
      throw start.startsWith('{"app":"$_app"') ? broken : notBackup;
    }
    if (json is! Map || json['app'] != _app) throw notBackup;
    final format = json['format'];
    final schema = json['schema'];
    if (format is! int || schema is! int) throw broken;
    if (format > _format || schema > db.schemaVersion) throw newer;
    final createdAt = DateTime.tryParse('${json['createdAt']}');
    final stored = json['tables'];
    if (format != _format || createdAt == null || stored is! Map) throw broken;

    final tables = <String, List<Map<String, Object?>>>{};
    for (final table in db.allTables) {
      final rows = stored[table.actualTableName];
      if (rows is! List || rows.any((r) => r is! Map<String, dynamic>)) {
        throw broken;
      }
      tables[table.actualTableName] = rows.cast<Map<String, dynamic>>();
    }
    return Backup(
      createdAt: createdAt,
      movementCount: tables[db.movements.actualTableName]!
          .where((r) => r['deleted_at'] == null && r['status'] == 'posted')
          .length,
      tables: tables,
    );
  }

  /// Replaces everything with the backup in [bytes], or changes nothing.
  Future<void> restore(Uint8List bytes) async {
    final backup = parse(bytes);
    try {
      await _replacing(() async {
        for (final table in db.allTables) {
          await db.customStatement('DELETE FROM "${table.actualTableName}"');
        }
        for (final table in db.allTables) {
          for (final row in backup.tables[table.actualTableName]!) {
            await _insert(table, row);
          }
        }
        await _check();
      });
    } on BackupException {
      rethrow;
    } catch (_) {
      // A rule of the database refused a row.
      throw const BackupException(BackupProblem.broken);
    }
  }

  /// Removes every record and starts over as a first launch; preferences stay.
  Future<void> wipe() => _replacing(() async {
    for (final table in db.allTables) {
      if (table.actualTableName == db.settings.actualTableName) continue;
      await db.customStatement('DELETE FROM "${table.actualTableName}"');
    }
    await (db.delete(
      db.settings,
    )..where((s) => s.key.isIn(_recordSettings))).go();
    await seedDatabase(db);
  });

  /// Runs [change] in one transaction that checks references only at the end,
  /// then tells every watcher.
  Future<void> _replacing(Future<void> Function() change) async {
    await db.transaction(() async {
      await db.customStatement('PRAGMA defer_foreign_keys = ON');
      await change();
    });
    db.markTablesUpdated(db.allTables);
  }

  /// Inserts the columns [table] has; others in the file are left out.
  Future<void> _insert(TableInfo table, Map<String, Object?> row) async {
    final names = <String>[];
    final values = <Object?>[];
    for (final column in table.$columns) {
      if (!row.containsKey(column.name)) continue;
      final value = row[column.name];
      // SQLite would take any value in any column and fail on reading it.
      final fits =
          value == null ||
          (column.driftSqlType == DriftSqlType.string
              ? value is String
              : value is int);
      if (!fits) throw const BackupException(BackupProblem.broken);
      names.add('"${column.name}"');
      values.add(value);
    }
    await db.customStatement(
      'INSERT INTO "${table.actualTableName}" (${names.join(', ')}) '
      'VALUES (${List.filled(values.length, '?').join(', ')})',
      values,
    );
  }

  /// What the app relies on: references that hold, rows it can read, the cash
  /// account and both "Diğer".
  Future<void> _check() async {
    const broken = BackupException(BackupProblem.broken);
    final dangling = await db.customSelect('PRAGMA foreign_key_check').get();
    if (dangling.isNotEmpty) throw broken;
    for (final table in db.allTables) {
      await db.select(table).get();
    }
    final accounts = await db.select(db.accounts).get();
    final categories = await db.select(db.categories).get();
    final cash = accounts.any(
      (a) => a.id == cashAccountId && a.kind == 'cash' && a.deletedAt == null,
    );
    final fallbacks = {
      for (final c in categories)
        if (c.isFallback && c.deletedAt == null) c.kind,
    };
    if (!cash || !fallbacks.containsAll(['expense', 'income'])) throw broken;
  }
}

final backupRepoProvider = Provider<BackupRepo>(
  (ref) => BackupRepo(ref.watch(databaseProvider)),
);
