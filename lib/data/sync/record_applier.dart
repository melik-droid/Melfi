import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/format/text.dart';
import '../db/change_tracking.dart';
import '../db/database.dart';
import '../db/stored_rows.dart';
import 'record_codec.dart';
import 'sync_server.dart';
import 'sync_store.dart';

/// What [RecordApplier.apply] found besides writing.
///
/// `parentReturned`: a category or rule that was deleted here came back to
/// life. This device has moved or dropped its records, so the account has to be
/// read again from the start.
///
/// `rules`: the recurring rules written from a version this device did not know
/// yet. What they generated here has to be judged again.
typedef Applied = ({bool parentReturned, Set<String> rules});

/// A row as stored, keyed by column name.
typedef _Row = Map<String, Object?>;

const _categories = 'categories';
const _statements = 'card_statements';
const _movements = 'movements';
const _purchases = 'installment_purchases';
const _rules = 'recurring_rules';
const _settings = 'settings';

/// The values of a JSON list handed in as one variable: thousands of ids would
/// not fit as variables of their own.
const _listed = '(SELECT value FROM json_each(?))';

/// Writes the account's records into this device's tables.
class RecordApplier {
  RecordApplier(this.db, this._store);

  final AppDatabase db;
  final SyncStore _store;

  /// Writes [records] in the caller's transaction. A record this device already
  /// knows is skipped, unless [again]; one older than what it knows, or that
  /// waits to be sent, always is. The next push settles the waiting ones.
  ///
  /// Throws [SyncServerFailure] for records the database cannot hold. The
  /// caller must let it end the transaction, or half of them would stay.
  ///
  /// Drift's watchers are not told: after its transaction the caller calls
  /// `db.markTablesUpdated(db.dataTables)`.
  Future<Applied> apply(
    List<ServerRecord> records, {
    bool again = false,
  }) async {
    try {
      return await _store.applying(() => _apply(records, again));
    } on SyncException {
      rethrow;
    } catch (_) {
      // A value of the wrong type, or a rule of the database refused a row.
      // The cause may quote the record, so it stays here.
      throw const SyncServerFailure();
    }
  }

  Future<Applied> _apply(List<ServerRecord> records, bool again) async {
    // Children may come before their parents. Off again when the transaction
    // ends.
    await db.customStatement('PRAGMA defer_foreign_keys = ON');
    final (:news, :rules) = await _choose(records, again);

    // All is decided in memory first, so that only final values are written.
    final plan = _Plan(news);
    final parentReturned = await _bringsParentBack(plan);
    await _settleNames(plan);
    await _settleStatements(plan);
    await _settleRuleDates(plan);

    await _write(plan);
    await _noteAsKnown(news);
    await _noteAsWaiting(plan.repaired);

    await _dropPendingOfDeletedRules();
    await _returnPendingOfLiveRules();
    await _leaveDeletedCategories();
    await _checkReferences();
    return (parentReturned: parentReturned, rules: rules);
  }

  // Which records to write

  /// The records to write, and the rules among them that are new to this
  /// device.
  Future<({List<ServerRecord> news, Set<String> rules})> _choose(
    List<ServerRecord> records,
    bool again,
  ) async {
    final news = <ServerRecord>[];
    final rules = <String>{};
    for (final MapEntry(key: kind, value: latest) in _latest(records).entries) {
      final entries = await _entries(kind, latest.keys);
      for (final record in latest.values) {
        final entry = entries[record.id];
        final no = entry?.no;
        final known = no != null && no >= record.no;
        // Another tab may have sent a newer version since the pages were read.
        final older = no != null && no > record.no;
        if (older || (known && !again) || (entry?.held ?? false)) continue;
        news.add(record);
        if (kind == _rules && !known) rules.add(record.id);
      }
    }
    return (news: news, rules: rules);
  }

  /// [records] by kind and id. A record stored again while the pages were read
  /// is in two of them: the higher number counts.
  Map<String, Map<String, ServerRecord>> _latest(List<ServerRecord> records) {
    final latest = <String, Map<String, ServerRecord>>{};
    for (final record in records) {
      final ServerRecord(:kind, :id, :no) = record;
      // It goes into statements as a table name.
      if (!syncOrder.contains(kind)) throw const SyncServerFailure();
      // The other settings are this device's own.
      if (kind == _settings && !syncedSettings.contains(id)) continue;
      final ofKind = latest[kind] ??= {};
      final other = ofKind[id];
      if (other == null || no > other.no) ofKind[id] = record;
    }
    return latest;
  }

  /// What is noted for the records [ids]. One is held when it waits to be sent,
  /// unless a rule wrote it and nobody has touched it since: that never beats
  /// what the account has.
  Future<Map<String, ({int? no, bool held})>> _entries(
    String kind,
    Iterable<String> ids,
  ) async {
    final rows = await _select(
      'SELECT e.record_id, e.server_no, '
      'e.waiting = 1 AND NOT EXISTS (SELECT 1 FROM movements m '
      "WHERE e.kind = '$_movements' AND m.id = e.record_id "
      'AND m.generated = 1) AS held '
      'FROM sync_entries e WHERE e.kind = ? AND e.record_id IN $_listed',
      [kind, _json(ids)],
    );
    return {
      for (final row in rows)
        row['record_id']! as String: (
          no: row['server_no'] as int?,
          held: row['held'] == 1,
        ),
    };
  }

  /// Whether a category or rule that is deleted here is live in [plan].
  Future<bool> _bringsParentBack(_Plan plan) async {
    for (final kind in [_categories, _rules]) {
      final live = plan.rows(kind).where(_isLive).map(_id);
      if (live.isEmpty) continue;
      final deleted = await _select(
        'SELECT 1 FROM $kind '
        'WHERE deleted_at IS NOT NULL AND id IN $_listed LIMIT 1',
        [_json(live)],
      );
      if (deleted.isNotEmpty) return true;
    }
    return false;
  }

  // What the unique indexes allow only once

  /// Two live categories of a kind with one name both stay, and the one with
  /// the larger id gets a number. "Diğer" never does: it cannot be renamed.
  Future<void> _settleNames(_Plan plan) async {
    final incoming = plan.rows(_categories).where(_isLive).toList();
    if (incoming.isEmpty) return;
    final live = [
      ...incoming,
      ...await _others(plan, _categories, 'deleted_at IS NULL'),
    ];
    final taken = {for (final row in live) _namePlace(row)};
    for (final rivals in _rivals(live, _namePlace)) {
      rivals.sort((a, b) {
        final fallback = _flag(b, 'is_fallback') - _flag(a, 'is_fallback');
        return fallback != 0 ? fallback : _id(a).compareTo(_id(b));
      });
      for (final row in rivals.skip(1)) {
        final name = row['name']! as String;
        var number = 2;
        do {
          row['name'] = '$name ($number)';
          row['name_key'] = trLower('$name ($number)');
          number++;
        } while (!taken.add(_namePlace(row)));
        plan.repair(_categories, row);
      }
    }
  }

  /// Of two live statements of a card and cut date the later one stays.
  Future<void> _settleStatements(_Plan plan) async {
    final incoming = plan.rows(_statements).where(_isLive).toList();
    if (incoming.isEmpty) return;
    final live = [
      ...incoming,
      ...await _others(plan, _statements, 'deleted_at IS NULL'),
    ];
    for (final rivals in _rivals(live, _cyclePlace)) {
      rivals.sort(_laterFirst);
      for (final row in rivals.skip(1)) {
        _delete(row);
        plan.repair(_statements, row);
      }
    }
  }

  /// Of two records of a rule for one date, one keeps the link: the user's
  /// before a generated one, then the later one. Deleted records count too,
  /// since they keep their date from being written again.
  Future<void> _settleRuleDates(_Plan plan) async {
    final incoming = [
      for (final row in plan.rows(_movements))
        if (row['rule_id'] != null) row,
    ];
    if (incoming.isEmpty) return;
    final ruleIds = {for (final row in incoming) row['rule_id']};
    final linked = [
      ...incoming,
      ...await _others(plan, _movements, 'rule_id IN $_listed', [
        _json(ruleIds),
      ]),
    ];
    for (final rivals in _rivals(linked, _datePlace)) {
      rivals.sort((a, b) {
        final generated = _flag(a, 'generated') - _flag(b, 'generated');
        return generated != 0 ? generated : _laterFirst(a, b);
      });
      for (final row in rivals.skip(1)) {
        if (await _onlyHere(plan, row)) {
          plan.withdrawn.add(_id(row));
          continue;
        }
        row['rule_id'] = null;
        row['rule_date'] = null;
        _delete(row);
        plan.repair(_movements, row);
      }
    }
  }

  /// Whether a rule wrote this movement here and no other device can know it.
  Future<bool> _onlyHere(_Plan plan, _Row row) async {
    if (_flag(row, 'generated') == 0) return false;
    if (plan.has(_movements, _id(row))) return false;
    final entry = await _entries(_movements, [_id(row)]);
    return entry[_id(row)]?.no == null;
  }

  /// The rows here that match [where] and that [plan] does not replace.
  Future<List<_Row>> _others(
    _Plan plan,
    String table,
    String where, [
    List<String> values = const [],
  ]) async => [
    for (final row in await _select(
      'SELECT * FROM $table WHERE $where',
      values,
    ))
      if (!plan.has(table, _id(row))) {...row},
  ];

  // Writing

  Future<void> _write(_Plan plan) async {
    await _withdraw(plan.withdrawn);
    await _removeOldInstallments(plan);
    await _freePlaces(plan);
    final tables = {for (final t in db.dataTables) t.actualTableName: t};
    // In one go: a first sync writes thousands of rows.
    await db.batch((batch) {
      for (final kind in syncOrder) {
        for (final row in plan.rows(kind)) {
          final (sql, values) = storedRowStatement(
            tables[kind]!,
            row,
            replace: true,
          );
          batch.customStatement(sql, values);
        }
      }
    });
    for (final key in plan.removedSettings) {
      await db.customStatement('DELETE FROM $_settings WHERE key = ?', [key]);
    }
  }

  /// Removes movements that were generated here and lost their date.
  Future<void> _withdraw(List<String> ids) async {
    if (ids.isEmpty) return;
    await db.customStatement('DELETE FROM $_movements WHERE id IN $_listed', [
      _json(ids),
    ]);
    await db.customStatement(
      "DELETE FROM sync_entries WHERE kind = '$_movements' "
      'AND record_id IN $_listed',
      [_json(ids)],
    );
  }

  /// A purchase replaces its installments: those it no longer has go.
  Future<void> _removeOldInstallments(_Plan plan) async {
    final purchases = plan.rows(_purchases).map(_id);
    if (purchases.isEmpty) return;
    await db.customStatement(
      'DELETE FROM $_movements '
      'WHERE purchase_id IN $_listed AND id NOT IN $_listed',
      [_json(purchases), _json(plan.installments)],
    );
  }

  /// Takes the rows about to be replaced out of the unique indexes, so that two
  /// that swap names or dates never collide on the way.
  Future<void> _freePlaces(_Plan plan) async {
    for (final (table, neutral) in [
      (_categories, "name_key = 'sync:' || id, deleted_at = 0"),
      (_statements, 'deleted_at = 0'),
      (_movements, 'rule_id = NULL, rule_date = NULL, deleted_at = 0'),
    ]) {
      final ids = plan.rows(table).map(_id);
      if (ids.isEmpty) continue;
      await db.customStatement(
        'UPDATE $table SET $neutral WHERE id IN $_listed',
        [_json(ids)],
      );
    }
  }

  /// Notes that this device has [news], with nothing left to send.
  Future<void> _noteAsKnown(List<ServerRecord> news) => db.batch((batch) {
    for (final record in news) {
      batch.customStatement(
        'INSERT INTO sync_entries '
        '(kind, record_id, server_no, waiting, changed_at) '
        'VALUES (?, ?, ?, 0, ?) '
        'ON CONFLICT (kind, record_id) DO UPDATE SET waiting = 0, '
        'server_no = excluded.server_no, changed_at = excluded.changed_at',
        [record.kind, record.id, record.no, record.changedAt],
      );
    }
  });

  /// Notes repaired rows as the triggers would, which are off now. They wait
  /// with their own time, so that a repair never beats a later change. In the
  /// row it may lie ahead, as the clock of the device that wrote it did; then
  /// the time the account noted counts.
  Future<void> _noteAsWaiting(List<(String kind, _Row row)> repaired) =>
      db.batch((batch) {
        for (final (kind, row) in repaired) {
          batch.customStatement(countChange);
          batch.customStatement(
            'INSERT INTO sync_entries '
            '(kind, record_id, waiting, version, changed_at) '
            'VALUES (?, ?, 1, $lastChange, ?) '
            'ON CONFLICT (kind, record_id) DO UPDATE SET waiting = 1, '
            'version = excluded.version, '
            'changed_at = MIN(changed_at, excluded.changed_at)',
            [kind, _id(row), _time(row) * 1000],
          );
        }
      });

  // What every device does by itself, so nothing is noted

  /// Moves live records of a deleted category to the kind's "Diğer", as
  /// deleting it does. They may have come from a device that did not know.
  Future<void> _leaveDeletedCategories() async {
    final fallbacks = await _select(
      'SELECT id, kind FROM $_categories '
      'WHERE is_fallback = 1 AND deleted_at IS NULL ORDER BY id',
    );
    for (final fallback in fallbacks) {
      for (final table in [_movements, _purchases, _rules]) {
        await db.customStatement(
          'UPDATE $table SET category_id = ? '
          'WHERE deleted_at IS NULL AND category_id IN '
          '(SELECT id FROM $_categories '
          'WHERE kind = ? AND deleted_at IS NOT NULL)',
          [fallback['id'], fallback['kind']],
        );
      }
    }
  }

  /// Deletes what still waits to be confirmed for a deleted rule.
  Future<void> _dropPendingOfDeletedRules() => db.customStatement(
    'UPDATE $_movements SET deleted_at = '
    '(SELECT r.deleted_at FROM $_rules r WHERE r.id = rule_id) '
    "WHERE deleted_at IS NULL AND status = 'pending' AND rule_id IN "
    '(SELECT id FROM $_rules WHERE deleted_at IS NOT NULL)',
  );

  /// Brings those back once their rule is live again. Reading the account again
  /// does not: a device that had yet to send one sent it as dropped.
  ///
  /// A user's own deletion is also the time of the record's last change, which
  /// a rule's never is.
  Future<void> _returnPendingOfLiveRules() => db.customStatement(
    'UPDATE $_movements SET deleted_at = NULL '
    "WHERE deleted_at <> updated_at AND status = 'pending' AND rule_id IN "
    '(SELECT id FROM $_rules WHERE deleted_at IS NULL)',
  );

  Future<void> _checkReferences() async {
    final dangling = await _select('PRAGMA foreign_key_check');
    if (dangling.isNotEmpty) throw const SyncServerFailure();
  }

  Future<List<_Row>> _select(
    String sql, [
    List<String> values = const [],
  ]) async {
    final rows = await db
        .customSelect(
          sql,
          variables: [for (final value in values) Variable<String>(value)],
        )
        .get();
    return [for (final row in rows) row.data];
  }
}

/// What is about to be written, as rows of their tables.
class _Plan {
  _Plan(List<ServerRecord> news) {
    for (final record in news) {
      if (record.kind == _settings && record.data.isEmpty) {
        removedSettings.add(record.id);
      } else {
        _add(record);
      }
    }
  }

  /// By table and id.
  final _rows = <String, Map<String, _Row>>{};

  /// Settings that were deleted elsewhere.
  final removedSettings = <String>[];

  /// The ids of all installments of the purchases here.
  final installments = <String>[];

  /// Rows a unique index would refuse, after they were changed to fit. Other
  /// devices have to hear of it.
  final repaired = <(String kind, _Row row)>[];

  /// Movements to remove for good.
  final withdrawn = <String>[];

  Iterable<_Row> rows(String table) => _rows[table]?.values ?? const [];

  bool has(String table, String id) => _rows[table]?.containsKey(id) ?? false;

  /// Writes [row] as it is now, whether it came in or was here.
  void repair(String table, _Row row) {
    (_rows[table] ??= {})[_id(row)] = row;
    repaired.add((table, row));
  }

  void _add(ServerRecord record) {
    final row = {...record.data};
    // Another record's row would be written, and this one noted.
    if (row[record.kind == _settings ? 'key' : 'id'] != record.id) {
      throw const SyncServerFailure();
    }
    if (record.kind == _purchases) {
      // Without the list every installment here would be deleted.
      final list = row.remove(_movements)! as List<Object?>;
      for (final item in list) {
        final installment = {...item! as _Row};
        if (installment['purchase_id'] != record.id) {
          throw const SyncServerFailure();
        }
        installments.add(_id(installment));
        (_rows[_movements] ??= {})[_id(installment)] = installment;
      }
    }
    (_rows[record.kind] ??= {})[record.id] = row;
  }
}

String _id(_Row row) => row['id']! as String;

int _time(_Row row) => row['updated_at']! as int;

/// 0 or 1. A record from an older schema may lack the column.
int _flag(_Row row, String column) => row[column] as int? ?? 0;

bool _isLive(_Row row) => row['deleted_at'] == null;

/// With the row's own time, so that every device writes the same.
void _delete(_Row row) => row['deleted_at'] ??= _time(row);

/// What a unique index allows one row for.
typedef _Place = (Object?, Object?);

_Place _namePlace(_Row category) => (category['kind'], category['name_key']);

_Place _cyclePlace(_Row statement) =>
    (statement['card_id'], statement['cut_date']);

_Place _datePlace(_Row movement) =>
    (movement['rule_id'], movement['rule_date']);

/// The rows that share a place, together.
List<List<_Row>> _rivals(List<_Row> rows, _Place Function(_Row) place) {
  final byPlace = <_Place, List<_Row>>{};
  for (final row in rows) {
    (byPlace[place(row)] ??= []).add(row);
  }
  return [
    for (final rivals in byPlace.values)
      if (rivals.length > 1) rivals,
  ];
}

/// The larger id first when the times are the same.
int _laterFirst(_Row a, _Row b) {
  final byTime = _time(b).compareTo(_time(a));
  return byTime != 0 ? byTime : _id(b).compareTo(_id(a));
}

String _json(Iterable<Object?> values) => jsonEncode([...values]);
