import 'dart:convert';

import 'package:drift/drift.dart';

import '../db/change_tracking.dart';
import '../db/database.dart';

/// Parents before children: a push follows it, so a pull never misses one.
const syncOrder = [
  'accounts',
  'cards',
  'categories',
  'personal_debts',
  'savings_goals',
  'loans',
  'recurring_rules',
  'installment_purchases',
  'movements',
  'card_statements',
  'wish_items',
  'set_asides',
  'settings',
];

/// The key a purchase holds its installments under.
const _installments = 'movements';

/// How much JSON one call carries at most, unless a single record is larger. A
/// slow line has to finish a call before it times out, or sync never gets
/// ahead.
const callBytes = 500000;

/// How much JSON [data] makes.
int bytesOf(Map<String, Object?> data) => utf8.encode(jsonEncode(data)).length;

/// Turns rows into the JSON records that sync sends, with the stored column
/// names and values, as a backup file has them.
class RecordCodec {
  RecordCodec(this.db);

  final AppDatabase db;

  /// The record as stored. A purchase holds its installments under 'movements'.
  /// Null when there is no row. A synced setting that is gone gives an empty map.
  Future<Map<String, Object?>?> read(String kind, String id) =>
      db.transaction(() async {
        // It goes into the statement as a table name.
        if (!syncOrder.contains(kind)) throw ArgumentError.value(kind, 'kind');
        final settings = kind == db.settings.actualTableName;
        final key = settings ? 'key' : 'id';
        final rows = await _rows('"$kind" WHERE "$key" = ?', [id]);
        if (rows.isEmpty) {
          return settings && syncedSettings.contains(id) ? {} : null;
        }
        final data = rows.single;
        if (kind != db.installmentPurchases.actualTableName) return data;
        return {
          ...data,
          _installments: await _rows(
            '"${db.movements.actualTableName}" WHERE purchase_id = ? '
            'ORDER BY installment_no',
            [id],
          ),
        };
      });

  /// Every synced record of this device, in [syncOrder].
  Future<
    List<({String kind, String id, int changedAt, Map<String, Object?> data})>
  >
  readAll() => db.transaction(() async {
    final movements = db.movements.actualTableName;
    final settings = db.settings.actualTableName;
    // Read once: installments go with their purchase, the others alone.
    final alone = <Map<String, Object?>>[];
    final installments = <Object?, List<Map<String, Object?>>>{};
    for (final row in await _rows('"$movements" ORDER BY installment_no')) {
      final purchase = row['purchase_id'];
      if (purchase == null) {
        alone.add(row);
      } else {
        (installments[purchase] ??= []).add(row);
      }
    }

    final records =
        <
          ({String kind, String id, int changedAt, Map<String, Object?> data})
        >[];
    for (final kind in syncOrder) {
      final rows = kind == movements ? alone : await _rows('"$kind"');
      for (final row in rows) {
        final id = row[kind == settings ? 'key' : 'id']! as String;
        if (kind == settings && !syncedSettings.contains(id)) continue;
        records.add((
          kind: kind,
          id: id,
          changedAt: (row['updated_at']! as int) * 1000,
          data: kind == db.installmentPurchases.actualTableName
              ? {...row, _installments: installments[id] ?? const []}
              : row,
        ));
      }
    }
    return records;
  });

  /// What the live records that others point at are called.
  Future<Map<(String kind, String id), String>> names() async {
    final rows = await db
        .customSelect(
          [
            for (final (table, column) in <(TableInfo, GeneratedColumn)>[
              (db.accounts, db.accounts.name),
              (db.cards, db.cards.name),
              (db.categories, db.categories.name),
              (db.personalDebts, db.personalDebts.personName),
              (db.savingsGoals, db.savingsGoals.name),
              (db.wishItems, db.wishItems.name),
            ])
              "SELECT '${table.actualTableName}' AS kind, id, "
                  '"${column.name}" AS name FROM "${table.actualTableName}" '
                  'WHERE deleted_at IS NULL',
          ].join(' UNION ALL '),
        )
        .get();
    return {
      for (final row in rows)
        (row.read<String>('kind'), row.read<String>('id')): row.read<String>(
          'name',
        ),
    };
  }

  Future<List<Map<String, Object?>>> _rows(
    String from, [
    List<String> values = const [],
  ]) async {
    final rows = await db
        .customSelect(
          'SELECT * FROM $from',
          variables: [for (final value in values) Variable<String>(value)],
        )
        .get();
    return [for (final row in rows) row.data];
  }
}
