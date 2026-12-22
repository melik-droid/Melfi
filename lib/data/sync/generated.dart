import 'package:drift/drift.dart';

import '../../domain/recurrence.dart';
import '../db/database.dart';
import 'sync_store.dart';

/// Removes the generated records of [rules] that were never sent and that
/// their rule, as it now is, would not write. Returns how many went.
///
/// [rules] are those a pull has just replaced with another device's version: a
/// device that was offline writes for a rule that another one has since
/// deleted, paused or moved. A device's own edits never withdraw its records:
/// what it wrote before the user deleted or moved the rule stays, as it does
/// without sync. No other device has the rows that go, so they go for good,
/// and nothing of it is noted.
Future<int> withdrawGenerated(
  AppDatabase db,
  SyncStore store, {
  required Set<String> rules,
}) async {
  if (rules.isEmpty) return 0;
  return store.applying(() async {
    final unsent = await _unsent(db, rules);
    final gone = <String>[];
    for (final MapEntry(key: ruleId, value: records) in unsent.entries) {
      gone.addAll(await _withdrawn(db, ruleId, records));
    }
    if (gone.isNotEmpty) {
      await (db.delete(db.movements)..where((m) => m.id.isIn(gone))).go();
      await (db.delete(db.syncEntries)..where(
            (e) =>
                e.kind.equals(db.movements.actualTableName) &
                e.recordId.isIn(gone),
          ))
          .go();
    }
    return gone.length;
  });
}

/// The records [rules] wrote that were never sent, by rule, earliest date first.
Future<Map<String, List<Movement>>> _unsent(
  AppDatabase db,
  Set<String> rules,
) async {
  final query =
      db.select(db.movements).join([
          innerJoin(
            db.syncEntries,
            db.syncEntries.kind.equals(db.movements.actualTableName) &
                db.syncEntries.recordId.equalsExp(db.movements.id),
            useColumns: false,
          ),
        ])
        ..where(
          db.movements.generated.equals(true) &
              db.movements.ruleId.isIn(rules) &
              db.syncEntries.waiting.equals(true) &
              db.syncEntries.serverNo.isNull(),
        )
        ..orderBy([OrderingTerm(expression: db.movements.ruleDate)]);
  final byRule = <String, List<Movement>>{};
  for (final row in await query.get()) {
    final record = row.readTable(db.movements);
    (byRule[record.ruleId!] ??= []).add(record);
  }
  return byRule;
}

/// The ids of [unsent] that the rule does not write. Each is judged against the
/// records that stay anyway and the earlier ones kept: one that goes, or is not
/// judged yet, must not use up a month or a count, or both of two would go.
Future<List<String>> _withdrawn(
  AppDatabase db,
  String ruleId,
  List<Movement> unsent,
) async {
  final rule = await (db.select(
    db.recurringRules,
  )..where((r) => r.id.equals(ruleId))).getSingle();
  final judged = {for (final m in unsent) m.id};
  final others =
      (await (db.select(
            db.movements,
          )..where((m) => m.ruleId.equals(ruleId))).get())
          .where((m) => !judged.contains(m.id))
          .toList();
  final gone = <String>[];
  for (final record in unsent) {
    // A deleted one was waiting when the rule was deleted here.
    final stays =
        record.deletedAt == null &&
        fallsOn(
          rule,
          record.ruleDate!,
          others: [
            for (final m in others)
              (date: m.ruleDate!, live: m.deletedAt == null),
          ],
          // As generating counts them.
          counted: rule.loanId == null
              ? others.length
              : others
                    .where((m) => m.deletedAt == null && m.status != 'skipped')
                    .length,
        );
    stays ? others.add(record) : gone.add(record.id);
  }
  return gone;
}
