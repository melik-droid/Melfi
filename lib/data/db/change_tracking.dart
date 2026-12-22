import 'package:drift/drift.dart';

import '../repos/wallet_settings.dart';
import 'database.dart';
import 'tables.dart';

/// The settings that describe the money, and so belong to the account; the
/// others stay on the device.
const syncedSettings = [
  defaultPaymentKey,
  cardSortKey,
  cardOrderKey,
  dueWarnDaysKey,
  'budget_warn_percent',
];

const _linked =
    "EXISTS (SELECT 1 FROM sync_state WHERE key = 'account') AND $_notApplying";
const _notApplying =
    "NOT EXISTS (SELECT 1 FROM sync_state WHERE key = 'applying')";

/// DROP and CREATE TEMP TRIGGER statements for [db]'s current tables.
///
/// Triggers, so that no write path can be forgotten. Temporary ones, made
/// anew from the tables at every opening, so that a new column or table needs
/// no migration for them.
List<String> changeTracking(AppDatabase db) => [
  for (final table in db.allTables)
    if (table == db.movements)
      ..._movements(db)
    else if (table is SyncColumns)
      ..._record(table, ignored: {if (table == db.recurringRules) _through(db)})
    else if (table == db.settings)
      ..._settings(db),
  ..._comesBack(db.categories.actualTableName),
  ..._comesBack(db.recurringRules.actualTableName),
];

/// A category or rule whose deletion is undone here. This device moved or
/// dropped the records of other devices that reached it meanwhile, and the undo
/// knows only its own. So the account has to be read again, as when a parent
/// comes back in a pull; see `SyncStore.readAgain`.
List<String> _comesBack(String name) => _trigger(
  'back_$name',
  'UPDATE',
  name,
  '$_linked AND OLD.deleted_at IS NOT NULL AND NEW.deleted_at IS NULL',
  "INSERT INTO sync_state (key, value) VALUES ('again', hex(randomblob(16))) "
      'ON CONFLICT (key) DO UPDATE SET value = excluded.value',
);

/// Moves whenever the rule is looked at; each device keeps its own.
String _through(AppDatabase db) => db.recurringRules.generatedThrough.name;

List<String> _record(TableInfo table, {Set<String> ignored = const {}}) {
  final name = table.actualTableName;
  final note = _note("'$name'", 'NEW.id', 'NEW.updated_at');
  return [
    ..._trigger('note_${name}_insert', 'INSERT', name, _linked, note),
    ..._trigger(
      'note_${name}_update',
      'UPDATE',
      name,
      '$_linked AND ${_changed(table, ignored)}',
      note,
    ),
  ];
}

/// An installment is part of its purchase's record, never one of its own.
List<String> _movements(AppDatabase db) {
  final table = db.movements;
  final name = table.actualTableName;
  final purchases = db.installmentPurchases.actualTableName;
  final note = _note(
    "CASE WHEN NEW.purchase_id IS NULL THEN '$name' ELSE '$purchases' END",
    'COALESCE(NEW.purchase_id, NEW.id)',
    'NEW.updated_at',
  );
  return [
    ..._trigger('note_${name}_insert', 'INSERT', name, _linked, note),
    ..._trigger(
      'note_${name}_update',
      'UPDATE',
      name,
      '$_linked AND ${_changed(table)}',
      note,
    ),
    // Fewer installments delete rows for good. Such a row still has the time
    // of an older change, so the purchase gives it, unless it went first.
    ..._trigger(
      'note_${name}_delete',
      'DELETE',
      name,
      '$_linked AND OLD.purchase_id IS NOT NULL',
      _note(
        "'$purchases'",
        'OLD.purchase_id',
        'COALESCE((SELECT updated_at FROM $purchases '
            'WHERE id = OLD.purchase_id), OLD.updated_at)',
      ),
    ),
    // The first touch makes a rule's record the user's own, with or without
    // an account: one may be linked later.
    ..._trigger(
      'touch_${name}_update',
      'UPDATE',
      name,
      '$_notApplying AND OLD.generated = 1 AND NEW.generated = 1 '
          'AND ${_changed(table)}',
      'UPDATE $name SET generated = 0 WHERE id = NEW.id',
    ),
  ];
}

List<String> _settings(AppDatabase db) {
  final table = db.settings;
  final name = table.actualTableName;
  final keys = [for (final key in syncedSettings) "'$key'"].join(', ');
  final note = _note("'$name'", 'NEW.key', 'NEW.updated_at');
  return [
    ..._trigger(
      'note_${name}_insert',
      'INSERT',
      name,
      '$_linked AND NEW.key IN ($keys)',
      note,
    ),
    ..._trigger(
      'note_${name}_update',
      'UPDATE',
      name,
      '$_linked AND NEW.key IN ($keys) AND ${_changed(table)}',
      note,
    ),
    // The row is gone and its time with it.
    ..._trigger(
      'note_${name}_delete',
      'DELETE',
      name,
      '$_linked AND OLD.key IN ($keys)',
      _note("'$name'", 'OLD.key', 'unixepoch()'),
    ),
  ];
}

List<String> _trigger(
  String name,
  String event,
  String table,
  String when,
  String body,
) => [
  'DROP TRIGGER IF EXISTS temp."$name"',
  'CREATE TEMP TRIGGER "$name" AFTER $event ON main."$table" '
      'WHEN $when BEGIN $body; END',
];

/// Counts one more change of this device; [lastChange] is its number. One count
/// for all records and kept apart from their entries, which come and go: the
/// server takes a lower number for an earlier change. It ends with the link; a new
/// name for the device does not touch it. The first is 2, as an entry that came without a change has 1.
const countChange =
    "INSERT INTO sync_state (key, value) VALUES ('changes', 2) "
    'ON CONFLICT (key) DO UPDATE SET value = value + 1';
const lastChange =
    "(SELECT CAST(value AS INTEGER) FROM sync_state WHERE key = 'changes')";

/// Notes a record as waiting. [seconds] is when it changed.
String _note(String kind, String id, String seconds) =>
    '$countChange; '
    'INSERT INTO sync_entries (kind, record_id, waiting, version, changed_at) '
    'VALUES ($kind, $id, 1, $lastChange, $seconds * 1000) '
    'ON CONFLICT (kind, record_id) DO UPDATE SET waiting = 1, '
    'version = excluded.version, changed_at = excluded.changed_at';

/// Whether an update changed more than the row's time and [ignored].
String _changed(TableInfo table, [Set<String> ignored = const {}]) {
  final columns = [
    for (final column in table.$columns)
      if (column.name != 'updated_at' && !ignored.contains(column.name))
        'OLD."${column.name}" IS NOT NEW."${column.name}"',
  ];
  return '(${columns.join(' OR ')})';
}
