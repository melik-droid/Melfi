import 'package:drift/drift.dart';

import '../../domain/recurrence.dart';
import '../db/database.dart';
import 'sync_store.dart';

/// Removes the generated records that were never sent and that their rule, as
/// it now is, would not write. Returns how many went.
///
/// [rules] are those a pull has just replaced with another device's version: a
/// device that was offline writes for a rule that another one has since
/// deleted, paused, moved or raised. A date the rule still writes is written
/// again, as the rule now says, when records are next generated. One that the
/// other device was already done with is not: it wrote nothing there, as while
/// the rule was paused, or its record is here with the rule. If that record is
/// yet to be sent it comes later. The device that has to send it keeps it, even
/// if a third one changes the rule before ([SyncStore.vouchFor]).
///
/// A device's own edits never withdraw its records: what it wrote before the
/// user deleted or moved the rule stays, as it does without sync.
///
/// For the other rules only the month counts. A device that moved a rule itself
/// writes on the new day, while the others, which did not know, have written
/// on the old one: the month then has its record, and a second one would be
/// paid twice.
///
/// No other device has the rows that go, so they go for good, and nothing of
/// it is noted.
Future<int> withdrawGenerated(
  AppDatabase db,
  SyncStore store, {
  required Set<String> rules,
}) async {
  return store.applying(() async {
    final unsent = await _unsent(db);
    final gone = <String>[];
    for (final MapEntry(key: ruleId, value: records) in unsent.entries) {
      gone.addAll(
        await _withdrawn(db, ruleId, records, replaced: rules.contains(ruleId)),
      );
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

/// `vouched`: this device has sent the rule since, or tried to, and so may have
/// told the account that the date is written.
typedef _Unsent = ({Movement record, bool vouched});

/// The records rules wrote that were never sent, by rule, earliest date first.
Future<Map<String, List<_Unsent>>> _unsent(AppDatabase db) async {
  final query =
      db.select(db.movements).join([
          innerJoin(
            db.syncEntries,
            db.syncEntries.kind.equals(db.movements.actualTableName) &
                db.syncEntries.recordId.equalsExp(db.movements.id),
          ),
        ])
        ..where(
          db.movements.generated.equals(true) &
              db.movements.ruleId.isNotNull() &
              db.syncEntries.waiting.equals(true) &
              db.syncEntries.serverNo.isNull(),
        )
        ..orderBy([OrderingTerm(expression: db.movements.ruleDate)]);
  final byRule = <String, List<_Unsent>>{};
  for (final row in await query.get()) {
    final record = row.readTable(db.movements);
    final vouched = row.readTable(db.syncEntries).version == 0;
    (byRule[record.ruleId!] ??= []).add((record: record, vouched: vouched));
  }
  return byRule;
}

/// The ids of [unsent] that the rule does not write. Each is judged against the
/// records that stay anyway and the earlier ones kept: one that goes, or is not
/// judged yet, must not use up a month or a count, or both of two would go.
/// Unless the rule was [replaced], only a filled month counts.
Future<List<String>> _withdrawn(
  AppDatabase db,
  String ruleId,
  List<_Unsent> unsent, {
  required bool replaced,
}) async {
  final rule = await (db.select(
    db.recurringRules,
  )..where((r) => r.id.equals(ruleId))).getSingle();
  final frequency = Frequency.values.byName(rule.frequency);
  final judged = {for (final u in unsent) u.record.id};
  final others =
      (await (db.select(
            db.movements,
          )..where((m) => m.ruleId.equals(ruleId))).get())
          .where((m) => !judged.contains(m.id))
          .toList();
  final gone = <String>[];
  for (final (:record, :vouched) in unsent) {
    final dates = [
      for (final m in others) (date: m.ruleDate!, live: m.deletedAt == null),
    ];
    // A deleted one was waiting when the rule was deleted here.
    final deleted = record.deletedAt != null;
    if (!replaced) {
      // Among a device's own there is nothing to choose, so none is added.
      if (!deleted && monthFilled(frequency, record.ruleDate!, dates)) {
        gone.add(record.id);
      }
      continue;
    }
    final through = rule.generatedThrough;
    final stays =
        !deleted &&
        (through == null || through.isBefore(record.ruleDate!)
            ? _asWritten(rule, record)
            : vouched) &&
        fallsOn(
          rule,
          record.ruleDate!,
          others: dates,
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

/// Whether [record] is what [rule] would write for its date now.
bool _asWritten(RecurringRule rule, Movement record) =>
    record.kind == rule.kind &&
    record.amountKurus == rule.amountKurus &&
    record.note == rule.name &&
    record.categoryId == rule.categoryId &&
    record.accountId == rule.accountId &&
    record.cardId == rule.cardId &&
    record.loanId == rule.loanId &&
    record.status == statusOf(rule);
