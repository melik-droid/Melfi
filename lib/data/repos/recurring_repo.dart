import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/dates.dart';
import '../../domain/recurrence.dart';
import '../db/database.dart';
import '../db/ids.dart';
import '../db/providers.dart';
import '../db/tables.dart';
import '../sync/sync_store.dart';
import 'wallet_settings.dart';

/// What the rule editor saves.
class RuleDraft {
  const RuleDraft({
    required this.kind,
    required this.name,
    required this.amountKurus,
    required this.isVariable,
    required this.schedule,
    this.endKind = 'never',
    this.endDate,
    this.remaining,
    required this.autoPost,
    this.remind = false,
    required this.payment,
    required this.categoryId,
  });

  /// income | expense
  final String kind;
  final String name;
  final int amountKurus;
  final bool isVariable;

  /// Its start date matters for a custom frequency only.
  final Schedule schedule;

  /// never | until | count
  final String endKind;
  final DateTime? endDate;

  /// How many more records may be written, for `count`.
  final int? remaining;
  final bool autoPost;

  /// Whether the phone should say so the day before.
  final bool remind;
  final PaymentRef payment;
  final String categoryId;
}

/// What [RecurringRepo.delete] took away, for undo.
class RuleRemoval {
  const RuleRemoval({required this.ruleId, required this.pendingIds});

  final String ruleId;
  final List<String> pendingIds;
}

/// Recurring rules and the movements they write (spec 8.6).
class RecurringRepo {
  RecurringRepo(this.db);

  final AppDatabase db;

  Stream<List<RecurringRule>> watchRules() =>
      (db.select(db.recurringRules)
            ..where((r) => r.deletedAt.isNull())
            ..orderBy([
              (r) => OrderingTerm(expression: r.createdAt),
              (r) => OrderingTerm(expression: r.id),
            ]))
          .watch();

  /// How many records count against each rule's end: all that carry its id,
  /// deleted ones included. A loan counts only installments still there, so a
  /// removed one is owed again.
  Stream<Map<String, int>> watchWritten() {
    final count = db.movements.id.count();
    final query = db.selectOnly(db.movements)
      ..addColumns([db.movements.ruleId, count])
      ..where(
        db.movements.ruleId.isNotNull() &
            (db.movements.loanId.isNull() |
                (db.movements.deletedAt.isNull() &
                    db.movements.status.equals('skipped').not())),
      )
      ..groupBy([db.movements.ruleId]);
    return query.watch().map(
      (rows) => {
        for (final row in rows)
          row.read(db.movements.ruleId)!: row.read(count)!,
      },
    );
  }

  /// The dates each rule has written.
  Stream<Map<String, List<RuleDate>>> watchDates() =>
      (db.select(db.movements)..where((m) => m.ruleId.isNotNull())).watch().map(
        (rows) {
          final dates = <String, List<RuleDate>>{};
          for (final m in rows) {
            (dates[m.ruleId!] ??= []).add(_dateOf(m));
          }
          return dates;
        },
      );

  /// Records waiting to be confirmed.
  Stream<List<Movement>> watchPending() => (db.select(
    db.movements,
  )..where((m) => m.deletedAt.isNull() & m.status.equals('pending'))).watch();

  /// Saves a new rule and writes what is already due. [backfill] is a passed
  /// date to write too.
  Future<String> add(RuleDraft d, {DateTime? backfill}) =>
      db.transaction(() async {
        final id = newId();
        final now = db.now();
        final today = dateOnly(now);
        await db
            .into(db.recurringRules)
            .insert(
              _companion(d).copyWith(
                id: Value(id),
                startDate: Value(
                  d.schedule.frequency == Frequency.custom
                      ? dateOnly(d.schedule.startDate)
                      : today,
                ),
                endCount: Value(d.endKind == 'count' ? d.remaining : null),
                createdAt: Value(now),
                updatedAt: Value(now),
              ),
            );
        final rule = await _rule(id);
        if (backfill != null) {
          await _insert(rule, dateOnly(backfill), byUser: true);
        }
        await _generate(rule, today);
        return id;
      });

  /// Saves the editor's changes; only dates from today on are affected, except
  /// for [backfill], a passed date to write too, unless the rule has written it
  /// or its month by now.
  ///
  /// Returns the ids of records the new version wrote at once, for the undo.
  /// Those of [writeOverdue] are not among them: they were due without the
  /// edit, so they stay when it is undone.
  Future<List<String>> update(String id, RuleDraft d, {DateTime? backfill}) =>
      db.transaction(() async {
        // What the user saw left was counted before these.
        final seen = (await _records(id)).length;
        await writeOverdue(id);
        final old = await _rule(id);
        final today = dateOnly(db.now());
        final dates = [for (final m in await _records(id)) _dateOf(m)];
        final passed = backfill == null ? null : dateOnly(backfill);
        final adds =
            passed != null &&
            !dates.any((w) => w.date == passed) &&
            !monthFilled(d.schedule.frequency, passed, dates);
        if (adds) dates.add((date: passed, live: true));
        await _write(
          id,
          _companion(d).copyWith(
            startDate: Value(
              d.schedule.frequency == Frequency.custom
                  ? dateOnly(d.schedule.startDate)
                  : dateOnly(old.createdAt),
            ),
            endCount: Value(
              d.endKind == 'count' ? seen + (d.remaining ?? 0) : null,
            ),
            generatedThrough: Value(
              editedThrough(
                old.generatedThrough,
                frequency: d.schedule.frequency,
                today: today,
                written: dates,
              ),
            ),
          ),
        );
        final rule = await _rule(id);
        return [
          if (adds) ?await _insert(rule, passed, byUser: true),
          ...await _generate(rule, today),
        ];
      });

  /// Undo of an edit, a pause or a resume. [remove] are the records that
  /// change wrote: they go, and their dates can be written again. Otherwise
  /// dates already generated stay so.
  Future<void> restore(
    RecurringRule snapshot, {
    List<String> remove = const [],
  }) => db.transaction(() async {
    final current = await _rule(snapshot.id);
    var through = snapshot.generatedThrough;
    final now = db.now();
    if (remove.isNotEmpty) {
      // The rule link goes too, freeing the date and the count.
      await (db.update(db.movements)..where((m) => m.id.isIn(remove))).write(
        MovementsCompanion(
          ruleId: const Value(null),
          ruleDate: const Value(null),
          deletedAt: Value(now),
          updatedAt: Value(now),
        ),
      );
    } else if (current.generatedThrough case final latest?) {
      // An edit may have closed the month; today and the days ahead are open
      // again.
      final yesterday = _yesterday(dateOnly(now));
      through = _later(through, latest.isAfter(yesterday) ? yesterday : latest);
    }
    // What is written stays, and must not count twice.
    for (final m in await _records(snapshot.id)) {
      through = _later(through, m.ruleDate!);
    }
    await db
        .update(db.recurringRules)
        .replace(
          snapshot.copyWith(generatedThrough: Value(through), updatedAt: now),
        );
  });

  Future<void> pause(String id) => db.transaction(() async {
    await writeOverdue(id);
    await _write(id, RecurringRulesCompanion(pausedAt: Value(db.now())));
  });

  /// Resumes without making up the paused dates. Returns the ids of records
  /// this wrote at once.
  Future<List<String>> resume(String id) => db.transaction(() async {
    final old = await _rule(id);
    final today = dateOnly(db.now());
    await _write(
      id,
      RecurringRulesCompanion(
        pausedAt: const Value(null),
        generatedThrough: Value(
          _later(old.generatedThrough, _yesterday(today)),
        ),
      ),
    );
    return _generate(await _rule(id), today);
  });

  /// Removes the rule and its waiting records; written ones stay.
  ///
  /// The records keep their own time and are not sent to other devices: each
  /// of those drops its rows when the deleted rule arrives, so one confirmed
  /// there in the meantime is not overwritten.
  Future<RuleRemoval> delete(String id) => db.transaction(() async {
    await writeOverdue(id);
    final pending =
        await (db.select(db.movements)..where(
              (m) =>
                  m.ruleId.equals(id) &
                  m.deletedAt.isNull() &
                  m.status.equals('pending'),
            ))
            .get();
    final ids = [for (final m in pending) m.id];
    final now = db.now();
    await SyncStore(db).applying(() => _setMovesDeleted(ids, now));
    await _write(id, RecurringRulesCompanion(deletedAt: Value(now)));
    return RuleRemoval(ruleId: id, pendingIds: ids);
  });

  Future<void> undoDelete(RuleRemoval r) => db.transaction(() async {
    // Noted: other devices have dropped these rows by themselves.
    await _setMovesDeleted(r.pendingIds, null, updatedAt: db.now());
    await _write(
      r.ruleId,
      const RecurringRulesCompanion(deletedAt: Value(null)),
    );
  });

  /// Undo of [add]: the rule and everything it wrote.
  Future<void> undoAdd(String id) => db.transaction(() async {
    final now = db.now();
    await (db.update(db.movements)..where((m) => m.ruleId.equals(id))).write(
      MovementsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
    await _write(id, RecurringRulesCompanion(deletedAt: Value(now)));
  });

  /// Writes every record that is due by [today]; returns how many.
  Future<int> generate(DateTime today) => db.transaction(() async {
    final rules = await (db.select(
      db.recurringRules,
    )..where((r) => r.deletedAt.isNull())).get();
    var written = 0;
    for (final rule in rules) {
      written += (await _generate(rule, dateOnly(today))).length;
    }
    return written;
  });

  /// Writes what one rule has due by [today]; returns the ids written.
  Future<List<String>> generateRule(String ruleId, DateTime today) => db
      .transaction(() async => _generate(await _rule(ruleId), dateOnly(today)));

  /// Writes what a rule still had due up to yesterday, as it was then. To be
  /// called before any change of it: the user can be faster than the generation,
  /// which waits for a pull. The change closes these dates, so they would be
  /// written nowhere, and other devices would take back what they wrote.
  Future<void> writeOverdue(String ruleId) =>
      generateRule(ruleId, _yesterday(dateOnly(db.now())));

  /// Confirms a waiting record with the real amount.
  Future<void> approve(String movementId, int amountKurus) =>
      _answer(movementId, 'pending', 'posted', amountKurus);

  Future<void> skip(String movementId) =>
      _answer(movementId, 'pending', 'skipped', null);

  /// Undo of [approve] or [skip].
  Future<void> reopen(String movementId, int amountKurus) =>
      _answer(movementId, null, 'pending', amountKurus);

  Future<void> _answer(String id, String? from, String to, int? amount) async {
    await (db.update(db.movements)..where(
          (m) => from == null
              ? m.id.equals(id)
              : m.id.equals(id) & m.status.equals(from),
        ))
        .write(
          MovementsCompanion(
            status: Value(to),
            amountKurus: amount == null ? const Value.absent() : Value(amount),
            updatedAt: Value(db.now()),
          ),
        );
  }

  /// Inside a transaction; returns the ids written.
  Future<List<String>> _generate(RecurringRule r, DateTime today) async {
    if (r.pausedAt != null || r.deletedAt != null) return const [];
    final added = <String>[];
    if (await _payable(r)) {
      final existing = await _records(r.id);
      final taken = {for (final m in existing) m.ruleDate};
      final written = r.loanId == null
          ? existing.length
          : existing
                .where((m) => m.deletedAt == null && m.status != 'skipped')
                .length;
      final due = dueDates(r, today: today, written: written);
      for (final date in due) {
        if (taken.contains(date)) continue;
        if (await _insert(r, date) case final id?) added.add(id);
      }
    }
    final through = r.generatedThrough;
    if (through == null || through.isBefore(today)) {
      await _write(
        r.id,
        RecurringRulesCompanion(generatedThrough: Value(today)),
      );
    }
    return added;
  }

  /// Writes the record of [r] for [date]; returns its id. If a row with that
  /// id already exists, an undo freed it (deleted and unlinked), so every
  /// column is overwritten with the new record. A live one was brought back
  /// since: it is kept, and null says that nothing was written.
  ///
  /// The record is marked as the rule's own unless the user chose the date
  /// ([byUser]) or the row comes back after an undo: that is a change made now.
  Future<String?> _insert(
    RecurringRule r,
    DateTime date, {
    bool byUser = false,
  }) async {
    final now = db.now();
    final id = ruleRecordId(r.id, date);
    final undone = await (db.select(
      db.movements,
    )..where((m) => m.id.equals(id))).getSingleOrNull();
    if (undone != null && undone.deletedAt == null) return null;
    await db
        .into(db.movements)
        .insertOnConflictUpdate(
          MovementsCompanion.insert(
            id: Value(id),
            kind: r.kind,
            amountKurus: r.amountKurus,
            date: date,
            note: Value(r.name),
            categoryId: Value(r.categoryId),
            accountId: Value(r.accountId),
            cardId: Value(r.cardId),
            toAccountId: const Value(null),
            personalDebtId: const Value(null),
            purchaseId: const Value(null),
            installmentNo: const Value(null),
            ruleId: Value(r.id),
            ruleDate: Value(date),
            loanId: Value(r.loanId),
            status: Value(statusOf(r)),
            generated: Value(!byUser && undone == null),
            createdAt: now,
            updatedAt: now,
            deletedAt: const Value(null),
          ),
        );
    return id;
  }

  /// Whether the rule's account or card is still in use.
  Future<bool> _payable(RecurringRule r) async {
    final card = r.cardId;
    if (card != null) {
      final row = await (db.select(
        db.cards,
      )..where((c) => c.id.equals(card))).getSingle();
      return row.deletedAt == null && row.archivedAt == null;
    }
    final row = await (db.select(
      db.accounts,
    )..where((a) => a.id.equals(r.accountId!))).getSingle();
    return row.deletedAt == null && row.archivedAt == null;
  }

  RecurringRulesCompanion _companion(RuleDraft d) {
    final s = d.schedule;
    final onCard = d.payment.kind == PaymentKind.card;
    final custom = s.frequency == Frequency.custom;
    return RecurringRulesCompanion(
      kind: Value(d.kind),
      name: Value(d.name.trim()),
      amountKurus: Value(d.amountKurus),
      isVariable: Value(d.isVariable),
      frequency: Value(s.frequency.name),
      weekday: Value(s.frequency == Frequency.weekly ? s.weekday : null),
      dayOfMonth: Value(s.dayOfMonth),
      anchorMonth: Value(s.anchorMonth),
      intervalCount: Value(custom ? s.intervalCount : null),
      intervalUnit: Value(custom ? s.intervalUnit?.name : null),
      endKind: Value(d.endKind),
      endDate: Value(d.endKind == 'until' ? d.endDate : null),
      autoPost: Value(d.autoPost && !d.isVariable),
      remind: Value(d.remind),
      accountId: Value(onCard ? null : d.payment.id),
      cardId: Value(onCard ? d.payment.id : null),
      categoryId: Value(d.categoryId),
    );
  }

  Future<RecurringRule> _rule(String id) =>
      (db.select(db.recurringRules)..where((r) => r.id.equals(id))).getSingle();

  /// Everything the rule wrote, deleted records included.
  Future<List<Movement>> _records(String id) =>
      (db.select(db.movements)..where((m) => m.ruleId.equals(id))).get();

  Future<void> _write(String id, RecurringRulesCompanion values) async {
    await (db.update(db.recurringRules)..where((r) => r.id.equals(id))).write(
      values.copyWith(updatedAt: Value(db.now())),
    );
  }

  /// [updatedAt] is the rows' new time, if any.
  Future<void> _setMovesDeleted(
    List<String> ids,
    DateTime? at, {
    DateTime? updatedAt,
  }) async {
    if (ids.isEmpty) return;
    await (db.update(db.movements)..where((m) => m.id.isIn(ids))).write(
      MovementsCompanion(
        deletedAt: Value(at),
        updatedAt: Value.absentIfNull(updatedAt),
      ),
    );
  }
}

RuleDate _dateOf(Movement m) => (date: m.ruleDate!, live: m.deletedAt == null);

DateTime _yesterday(DateTime today) =>
    DateTime(today.year, today.month, today.day - 1);

DateTime _later(DateTime? a, DateTime b) => a == null || a.isBefore(b) ? b : a;

final recurringRepoProvider = Provider<RecurringRepo>(
  (ref) => RecurringRepo(ref.watch(databaseProvider)),
);
