import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../db/providers.dart';
import 'sync_store.dart';

/// How far the account had been read at some moment.
typedef EditMark = ({int epoch, int cursor});

typedef _Key = (String kind, String id);

/// Saves of the user that began with an older state of a record: a form that
/// was open for a while, or an undo. A pull may have changed the record since,
/// and the user has not seen that. The save still wins as the later change, but
/// the version it writes over has to be listed.
///
/// The server lists what it takes for a conflict, and it takes a change for one
/// when it comes without the number of the version it writes over. So that
/// number is forgotten here, in the transaction of the save. If the version was
/// this device's own, from another form or tab, the server sees that, and lists
/// nothing.
class UserEdits {
  UserEdits(this.db) : _store = SyncStore(db);

  final AppDatabase db;
  final SyncStore _store;

  /// Runs [write], which saves a form that was opened with the rows [opened].
  ///
  /// One that was deleted on another device meanwhile comes back with the edit,
  /// as when the edit is made on a device that has yet to hear of the deletion.
  /// Not with [revive] off, for a change that is no reason to bring it back.
  Future<T> over<T>(
    List<DataClass> opened,
    Future<T> Function() write, {
    bool revive = true,
  }) async {
    if (await _store.account() == null) return write();
    return db.transaction(() async {
      final unseen = [
        for (final row in opened) ?await _unseen(row, revive: revive),
      ];
      final result = await write();
      await _forgetNumbers(unseen);
      return result;
    });
  }

  /// Now, for a later [since].
  Future<EditMark> mark() async {
    final place = await _store.whereAt();
    return (epoch: place.epoch, cursor: place.cursor);
  }

  /// Runs [write], which knows the records only as they were at [mark]: an
  /// undo, or a form that cannot name the rows it was opened with.
  Future<T> since<T>(Future<EditMark> mark, Future<T> Function() write) async {
    if (await _store.account() == null) return write();
    final (:epoch, :cursor) = await mark;
    return db.transaction(() async {
      // The numbers of another set say nothing about this one.
      final from = await _store.epoch() == epoch ? cursor : 0;
      final news =
          await (db.select(db.syncEntries)..where(
                (e) =>
                    e.waiting.equals(false) &
                    e.serverNo.isBiggerThanValue(from),
              ))
              .get();
      final result = await write();
      await _forgetNumbers([for (final e in news) (e.kind, e.recordId)]);
      return result;
    });
  }

  /// The key of the record of [opened] if the row is another one by now and
  /// the last change was not made here. One that waits was: whoever made it
  /// saw what the account had.
  Future<_Key?> _unseen(DataClass opened, {required bool revive}) async {
    final table = _tableOf(opened);
    final kind = table.actualTableName;
    final before = _values(opened);
    final id = before['id']! as String;
    final entry =
        await (db.select(db.syncEntries)
              ..where((e) => e.kind.equals(kind) & e.recordId.equals(id)))
            .getSingleOrNull();
    if (entry == null || entry.waiting) return null;
    final row = await db
        .customSelect(
          'SELECT * FROM "$kind" WHERE id = ?',
          variables: [Variable(id)],
        )
        .getSingleOrNull();
    if (row == null) return null;
    final now = _values(await table.map(row.data) as DataClass);

    // Both have to differ. A row can get a new time and nothing else, as a rule
    // does whenever it is looked at. And what every device does by itself, such
    // as moving the records of a deleted category, leaves the time alone.
    final changed = now.keys.where((column) => now[column] != before[column]);
    if (!changed.contains('updated_at') || changed.every(_times.contains)) {
      return null;
    }
    if (now['deleted_at'] != null && before['deleted_at'] == null) {
      if (!revive) return null;
      await _revive(table, id);
    }
    return (kind, id);
  }

  static const _times = {'updated_at', 'generated_through'};

  Map<String, Object?> _values(DataClass row) => {
    for (final MapEntry(:key, :value)
        in (row as Insertable).toColumns(false).entries)
      key: (value as Variable).value,
  };

  TableInfo _tableOf(DataClass row) => switch (row) {
    Account() => db.accounts,
    CardRow() => db.cards,
    Category() => db.categories,
    Movement() => db.movements,
    InstallmentPurchase() => db.installmentPurchases,
    RecurringRule() => db.recurringRules,
    Loan() => db.loans,
    PersonalDebt() => db.personalDebts,
    SavingsGoal() => db.savingsGoals,
    WishItem() => db.wishItems,
    _ => throw ArgumentError.value(row.runtimeType, 'opened'),
  };

  /// Brings a deleted row back, a purchase with its installments, for a save
  /// that follows at once.
  Future<void> _revive(TableInfo table, String id) async {
    Future<void> live(TableInfo table, String key, [String also = '']) =>
        db.customUpdate(
          'UPDATE "${table.actualTableName}" '
          'SET deleted_at = NULL, updated_at = ?$also WHERE $key = ?',
          variables: [Variable(db.now()), Variable(id)],
          updates: {table},
        );
    // Its name may be taken by now. The save writes the one in the form, after
    // it has checked that.
    await live(
      table,
      'id',
      table == db.categories ? ", name_key = 'revived:' || id" : '',
    );
    if (table == db.installmentPurchases) {
      await live(db.movements, 'purchase_id');
    }
  }

  /// Of the records [keys], those that wait by now.
  Future<void> _forgetNumbers(List<_Key> keys) async {
    if (keys.isEmpty) return;
    await db.customUpdate(
      'UPDATE sync_entries SET server_no = NULL WHERE waiting = 1 '
      "AND kind || ' ' || record_id IN (SELECT value FROM json_each(?))",
      variables: [
        Variable(jsonEncode([for (final (kind, id) in keys) '$kind $id'])),
      ],
      updates: {db.syncEntries},
    );
  }
}

final userEditsProvider = Provider<UserEdits>(
  (ref) => UserEdits(ref.watch(databaseProvider)),
);
