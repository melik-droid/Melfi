import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../db/providers.dart';
import '../db/seed.dart';
import 'wallet_settings.dart';
import '../../l10n/l10n.dart';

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

String backupFileName(AppLocalizations l10n, DateTime now) =>
    l10n.backupFileName(
      '${now.year}-${now.month.toString().padLeft(2, '0')}-'
      '${now.day.toString().padLeft(2, '0')}',
    );

const _app = 'melfi';

/// Where the JSON object that opens [bytes] closes, or null if it never does.
int? _objectEnd(Uint8List bytes) {
  const quote = 0x22, backslash = 0x5C, open = 0x7B, close = 0x7D;
  var depth = 0;
  var inText = false;
  for (var i = 0; i < bytes.length; i++) {
    final byte = bytes[i];
    if (inText) {
      if (byte == backslash) {
        i++;
      } else if (byte == quote) {
        inText = false;
      }
    } else if (byte == quote) {
      inText = true;
    } else if (byte == open) {
      depth++;
    } else if (byte == close && --depth == 0) {
      return i + 1;
    }
  }
  return null;
}

const _format = 1;

/// Tables added in schema 3; older backups do not have them.
const _savingsTables = {'savings_goals', 'wish_items', 'set_asides'};

/// Settings that point at records, and so leave with them.
const _recordSettings = [
  defaultPaymentKey,
  cardSortKey,
  cardOrderKey,
  'budget_notices_sent',
];

/// Copies the user's data into a file and back, and empties it.
class BackupRepo {
  BackupRepo(this.db);

  final AppDatabase db;

  /// Every row of every data table, soft deleted ones included, as UTF-8 JSON.
  Future<Uint8List> export() => db.transaction(() async {
    final tables = <String, Object>{};
    for (final table in db.dataTables) {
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

    Object? json;
    try {
      json = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      final start = utf8.decode(bytes.take(32).toList(), allowMalformed: true);
      if (!start.startsWith('{"app":"$_app"')) throw notBackup;
      // Android can write over a longer file without cutting off the rest.
      final end = _objectEnd(bytes);
      if (end == null) throw broken;
      try {
        json = jsonDecode(utf8.decode(Uint8List.sublistView(bytes, 0, end)));
      } on FormatException {
        throw broken;
      }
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
    for (final table in db.dataTables) {
      final name = table.actualTableName;
      // Backups made before schema 3 have no savings tables: empty.
      final rows =
          stored[name] ??
          (schema < 3 && _savingsTables.contains(name) ? const [] : null);
      if (rows is! List || rows.any((r) => r is! Map<String, dynamic>)) {
        throw broken;
      }
      tables[name] = rows.cast<Map<String, dynamic>>();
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
        for (final table in db.dataTables) {
          await db.customStatement('DELETE FROM "${table.actualTableName}"');
        }
        for (final table in db.dataTables) {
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

  /// Removes every record and starts over as a first launch, with the starter
  /// names in [language]; preferences stay.
  Future<void> wipe({required String language}) => _replacing(() async {
    for (final table in db.dataTables) {
      if (table.actualTableName == db.settings.actualTableName) continue;
      await db.customStatement('DELETE FROM "${table.actualTableName}"');
    }
    await (db.delete(
      db.settings,
    )..where((s) => s.key.isIn(_recordSettings))).go();
    await seedDatabase(db, language);
  });

  /// Runs [change] in one transaction that checks references only at the end,
  /// then tells every watcher.
  Future<void> _replacing(Future<void> Function() change) async {
    await db.transaction(() async {
      await db.customStatement('PRAGMA defer_foreign_keys = ON');
      await change();
    });
    db.markTablesUpdated(db.dataTables);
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
    for (final table in db.dataTables) {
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
