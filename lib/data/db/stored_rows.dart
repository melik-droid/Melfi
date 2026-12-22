import 'package:drift/drift.dart';

import 'database.dart';

/// Writes [row], keyed by column name. Unknown keys are left out, missing ones
/// get the column's default, also when the row exists ([replace]).
/// Throws [FormatException] for a value of the wrong type.
///
/// Replacing touches only the row with the same primary key: any other rule of
/// the database still refuses, so no other row is ever deleted to make room.
/// Drift's watchers are not told; the caller does that.
Future<void> writeStoredRow(
  AppDatabase db,
  TableInfo table,
  Map<String, Object?> row, {
  bool replace = false,
}) async {
  final (sql, values) = storedRowStatement(table, row, replace: replace);
  await db.customStatement(sql, values);
}

/// The statement [writeStoredRow] runs, for writing many rows in one batch.
(String sql, List<Object?> values) storedRowStatement(
  TableInfo table,
  Map<String, Object?> row, {
  bool replace = false,
}) {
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
    // The value stays out of the text: it is the user's.
    if (!fits) {
      throw FormatException(
        'Wrong type for ${table.actualTableName}.${column.name}',
      );
    }
    names.add('"${column.name}"');
    values.add(value);
  }
  var sql =
      'INSERT INTO "${table.actualTableName}" (${names.join(', ')}) '
      'VALUES (${List.filled(values.length, '?').join(', ')})';
  if (replace) {
    final key = [for (final column in table.$primaryKey) '"${column.name}"'];
    // A column left out of the insert is its default in `excluded`.
    final updates = [
      for (final column in table.$columns)
        '"${column.name}" = excluded."${column.name}"',
    ];
    sql +=
        ' ON CONFLICT (${key.join(', ')}) '
        'DO UPDATE SET ${updates.join(', ')}';
  }
  return (sql, values);
}
