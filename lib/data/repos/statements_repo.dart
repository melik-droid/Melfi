import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/converters.dart';
import '../db/database.dart';
import '../db/ids.dart';
import '../db/providers.dart';

/// Card statement amounts, one per card and cut date.
class StatementsRepo {
  StatementsRepo(this.db);

  final AppDatabase db;

  static const _day = DateOnlyConverter();

  Stream<List<CardStatement>> watchAll() => (db.select(
    db.cardStatements,
  )..where((s) => s.deletedAt.isNull())).watch();

  Future<CardStatement?> _live(String cardId, DateTime cut) =>
      (db.select(db.cardStatements)..where(
            (s) =>
                s.cardId.equals(cardId) &
                s.cutDate.equals(_day.toSql(cut)) &
                s.deletedAt.isNull(),
          ))
          .getSingleOrNull();

  Future<void> _write(String id, CardStatementsCompanion values) =>
      (db.update(db.cardStatements)..where((s) => s.id.equals(id))).write(
        values.copyWith(updatedAt: Value(db.now())),
      );

  /// Saves the amount of the statement cut on [cut]; returns the statement as
  /// it was, or null if there was none.
  Future<CardStatement?> save(
    String cardId,
    DateTime cut,
    int amountKurus,
  ) async {
    if (amountKurus < 0) {
      throw ArgumentError.value(amountKurus, 'amountKurus', 'is negative');
    }
    return db.transaction(() async {
      final previous = await _live(cardId, cut);
      if (previous == null) {
        final now = db.now();
        // A derived id keeps one row per cycle across devices; overwriting on
        // conflict revives a row soft-deleted by undo.
        await db
            .into(db.cardStatements)
            .insertOnConflictUpdate(
              CardStatementsCompanion.insert(
                id: Value(statementId(cardId, cut)),
                cardId: cardId,
                cutDate: cut,
                amountKurus: amountKurus,
                createdAt: now,
                updatedAt: now,
                deletedAt: const Value(null),
              ),
            );
      } else {
        await _write(
          previous.id,
          CardStatementsCompanion(amountKurus: Value(amountKurus)),
        );
      }
      return previous;
    });
  }

  /// Undo of [save], given what it returned.
  Future<void> undoSave(String cardId, DateTime cut, CardStatement? previous) =>
      db.transaction(() async {
        final current = await _live(cardId, cut);
        if (current == null) return;
        await _write(
          current.id,
          previous == null
              ? CardStatementsCompanion(deletedAt: Value(db.now()))
              : CardStatementsCompanion(
                  amountKurus: Value(previous.amountKurus),
                ),
        );
      });
}

final statementsRepoProvider = Provider<StatementsRepo>(
  (ref) => StatementsRepo(ref.watch(databaseProvider)),
);
