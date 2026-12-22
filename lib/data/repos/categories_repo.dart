import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/text.dart';
import '../../domain/ledger.dart';
import '../db/database.dart';
import '../db/providers.dart';
import '../db/tables.dart';
import '../sync/sync_store.dart';

/// A live category of the same kind already has this name.
class DuplicateCategoryName implements Exception {
  const DuplicateCategoryName();

  @override
  String toString() => 'DuplicateCategoryName';
}

/// What [CategoriesRepo.delete] changed, so the undo can put it back.
class CategoryRemoval {
  const CategoryRemoval({
    required this.category,
    required this.movementIds,
    required this.purchaseIds,
    required this.ruleIds,
  });

  /// The category as it was before the delete.
  final Category category;

  /// Rows that were moved to "Diğer".
  final List<String> movementIds, purchaseIds, ruleIds;
}

/// Expense and income categories.
class CategoriesRepo {
  CategoriesRepo(this.db);

  final AppDatabase db;

  Future<Category> _byId(String id) =>
      (db.select(db.categories)..where((c) => c.id.equals(id))).getSingle();

  Future<void> _write(String id, CategoriesCompanion values) =>
      (db.update(db.categories)..where((c) => c.id.equals(id))).write(
        values.copyWith(updatedAt: Value(db.now())),
      );

  /// Live categories: expense first, then income, each in display order.
  Stream<List<Category>> watchAll() =>
      (db.select(
        db.categories,
      )..where((c) => c.deletedAt.isNull())).watch().map(
        (rows) => [...rows]
          ..sort((a, b) {
            final byKind = a.kind.compareTo(b.kind);
            return byKind != 0 ? byKind : compareCategories(a, b);
          }),
      );

  /// A new category, placed after the others of its [kind] ("Diğer" still
  /// shows last).
  Future<String> add({
    required String kind,
    required String name,
    required String icon,
    int? color,
    List<String> keywords = const [],
    int? monthlyLimitKurus,
  }) => db.transaction(() async {
    final trimmed = _name(name);
    _checkLimit(kind, monthlyLimitKurus);
    await _checkUnique(kind, trimmed);
    final max = db.categories.sortOrder.max();
    final last =
        await (db.selectOnly(db.categories)
              ..addColumns([max])
              ..where(
                db.categories.kind.equals(kind) &
                    db.categories.deletedAt.isNull(),
              ))
            .map((r) => r.read(max))
            .getSingle();
    final id = newId();
    final now = db.now();
    await db
        .into(db.categories)
        .insert(
          CategoriesCompanion.insert(
            id: Value(id),
            name: trimmed,
            nameKey: trLower(trimmed),
            kind: kind,
            icon: icon,
            color: Value(color),
            keywords: Value(_keywords(keywords)),
            monthlyLimitKurus: Value(monthlyLimitKurus),
            sortOrder: Value(last == null ? 0 : last + 1),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  });

  /// Changes a category. "Diğer" keeps its name.
  Future<void> update(
    String id, {
    required String name,
    required String icon,
    int? color,
    required List<String> keywords,
    required int? monthlyLimitKurus,
  }) => db.transaction(() async {
    final row = await _byId(id);
    final trimmed = _name(name);
    _checkLimit(row.kind, monthlyLimitKurus);
    if (row.isFallback && trimmed != row.name) {
      throw StateError('"${row.name}" cannot be renamed.');
    }
    await _checkUnique(row.kind, trimmed, except: id);
    await _write(
      id,
      CategoriesCompanion(
        name: Value(trimmed),
        nameKey: Value(trLower(trimmed)),
        icon: Value(icon),
        color: Value(color),
        keywords: Value(_keywords(keywords)),
        monthlyLimitKurus: Value(monthlyLimitKurus),
      ),
    );
  });

  /// Sets the monthly limit of an expense category; null removes it.
  Future<void> setLimit(String id, int? kurus) => db.transaction(() async {
    _checkLimit((await _byId(id)).kind, kurus);
    await _write(id, CategoriesCompanion(monthlyLimitKurus: Value(kurus)));
  });

  /// Puts back [snapshot] as it was (undo of an edit). If a category of another
  /// device has taken its name meanwhile, it gets a number, as after a pull.
  Future<void> restore(Category snapshot) => db.transaction(() async {
    final Category(:id, :kind) = snapshot;
    var name = snapshot.name;
    for (var number = 2; await _taken(kind, name, except: id); number++) {
      name = '${snapshot.name} ($number)';
    }
    await db
        .update(db.categories)
        .replace(
          snapshot.copyWith(
            name: name,
            nameKey: trLower(name),
            updatedAt: db.now(),
          ),
        );
  });

  /// Soft deletes the category and moves its live movements, installment
  /// purchases and recurring rules to the kind's "Diğer". The move is not an
  /// edit of those records: their time stays and nothing is noted for sync, or
  /// it would win over a real edit made on another device.
  Future<CategoryRemoval> delete(String id) => db.transaction(() async {
    final row = await _byId(id);
    if (row.isFallback) {
      throw StateError('"${row.name}" cannot be deleted.');
    }
    final fallback =
        await (db.select(db.categories)..where(
              (c) =>
                  c.kind.equals(row.kind) &
                  c.isFallback.equals(true) &
                  c.deletedAt.isNull(),
            ))
            .getSingle();
    final movementIds =
        await (db.selectOnly(db.movements)
              ..addColumns([db.movements.id])
              ..where(
                db.movements.categoryId.equals(id) &
                    db.movements.deletedAt.isNull(),
              ))
            .map((r) => r.read(db.movements.id)!)
            .get();
    final purchaseIds =
        await (db.selectOnly(db.installmentPurchases)
              ..addColumns([db.installmentPurchases.id])
              ..where(
                db.installmentPurchases.categoryId.equals(id) &
                    db.installmentPurchases.deletedAt.isNull(),
              ))
            .map((r) => r.read(db.installmentPurchases.id)!)
            .get();
    final ruleIds =
        await (db.selectOnly(db.recurringRules)
              ..addColumns([db.recurringRules.id])
              ..where(
                db.recurringRules.categoryId.equals(id) &
                    db.recurringRules.deletedAt.isNull(),
              ))
            .map((r) => r.read(db.recurringRules.id)!)
            .get();
    await SyncStore(db)
        .applying(() => _point(fallback.id, movementIds, purchaseIds, ruleIds));
    await _write(id, CategoriesCompanion(deletedAt: Value(db.now())));
    return CategoryRemoval(
      category: row,
      movementIds: movementIds,
      purchaseIds: purchaseIds,
      ruleIds: ruleIds,
    );
  });

  /// Undo of [delete]: the category and exactly the rows it moved come back.
  Future<void> undoDelete(CategoryRemoval r) => db.transaction(() async {
    await restore(r.category);
    // Noted: other devices have moved these rows by themselves.
    await _point(
      r.category.id,
      r.movementIds,
      r.purchaseIds,
      r.ruleIds,
      at: db.now(),
    );
  });

  /// Points the given rows at [categoryId]; [at] is their new time, if any.
  Future<void> _point(
    String categoryId,
    List<String> movementIds,
    List<String> purchaseIds,
    List<String> ruleIds, {
    DateTime? at,
  }) async {
    final updatedAt = Value.absentIfNull(at);
    await (db.update(db.movements)..where((m) => m.id.isIn(movementIds))).write(
      MovementsCompanion(categoryId: Value(categoryId), updatedAt: updatedAt),
    );
    await (db.update(
      db.installmentPurchases,
    )..where((p) => p.id.isIn(purchaseIds))).write(
      InstallmentPurchasesCompanion(
        categoryId: Value(categoryId),
        updatedAt: updatedAt,
      ),
    );
    await (db.update(
      db.recurringRules,
    )..where((r) => r.id.isIn(ruleIds))).write(
      RecurringRulesCompanion(
        categoryId: Value(categoryId),
        updatedAt: updatedAt,
      ),
    );
  }

  Future<void> _checkUnique(String kind, String name, {String? except}) async {
    if (await _taken(kind, name, except: except)) {
      throw const DuplicateCategoryName();
    }
  }

  /// Whether a live category of [kind] other than [except] has [name].
  Future<bool> _taken(String kind, String name, {String? except}) async {
    final same =
        await (db.select(db.categories)..where(
              (c) =>
                  c.kind.equals(kind) &
                  c.nameKey.equals(trLower(name)) &
                  c.deletedAt.isNull() &
                  (except == null
                      ? const Constant(true)
                      : c.id.equals(except).not()),
            ))
            .get();
    return same.isNotEmpty;
  }
}

String _name(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) {
    throw ArgumentError.value(name, 'name', 'is blank');
  }
  return trimmed;
}

/// Only expense categories have a limit, and it is above zero.
void _checkLimit(String kind, int? kurus) {
  if (kurus == null) return;
  if (kurus <= 0 || kind != 'expense') {
    throw ArgumentError.value(kurus, 'monthlyLimitKurus', 'is not allowed');
  }
}

/// Trimmed, without blanks.
List<String> _keywords(List<String> keywords) => [
  for (final k in keywords)
    if (k.trim().isNotEmpty) k.trim(),
];

final categoriesRepoProvider = Provider<CategoriesRepo>(
  (ref) => CategoriesRepo(ref.watch(databaseProvider)),
);
