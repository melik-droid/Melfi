import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/db/tables.dart';
import 'package:melfi/data/repos/cards_repo.dart';
import 'package:melfi/data/repos/categories_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';

import '../support/db.dart';

void main() {
  late AppDatabase db;
  late CategoriesRepo repo;
  var t = DateTime(2026, 11, 30, 10);

  setUp(() {
    t = DateTime(2026, 11, 30, 10);
    db = testDb(clock: () => t);
    repo = CategoriesRepo(db);
  });
  tearDown(() => db.close());

  void tick() => t = t.add(const Duration(seconds: 5));
  final otherExpense = seedId('cat-exp-10');
  final otherIncome = seedId('cat-inc-3');
  Future<Category> category(String id) =>
      (db.select(db.categories)..where((c) => c.id.equals(id))).getSingle();

  test('add stores the name key and sorts before Diğer', () async {
    final id = await repo.add(
      kind: 'expense',
      name: '  Kırtasiye ',
      icon: 'pencil',
      color: 0x2D5BE3,
      keywords: [' kalem ', '  ', 'defter'],
    );
    final c = await category(id);
    expect(c.name, 'Kırtasiye');
    expect(c.nameKey, 'kırtasiye');
    expect(c.keywords, ['kalem', 'defter']);
    expect(c.color, 0x2D5BE3);
    expect(c.sortOrder, 11);
    expect(c.createdAt, t);
    expect(c.updatedAt, t);

    final all = await repo.watchAll().first;
    final expense = [
      for (final c in all)
        if (c.kind == 'expense') c.name,
    ];
    expect(expense.sublist(expense.length - 2), ['Kırtasiye', 'Diğer']);
    expect(all.first.kind, 'expense');
    expect(all.last.kind, 'income');
    expect(all.last.name, 'Diğer');
  });

  test(
    'same name in the same kind is refused, Turkish case included',
    () async {
      Future<String> add(String name, {String kind = 'expense'}) =>
          repo.add(kind: kind, name: name, icon: 'tag');
      await expectLater(add('MARKET'), throwsA(isA<DuplicateCategoryName>()));
      await expectLater(add(' market '), throwsA(isA<DuplicateCategoryName>()));
      await add('ilaç');
      await expectLater(add('İLAÇ'), throwsA(isA<DuplicateCategoryName>()));
      await add('Market', kind: 'income');

      final yemek = seedId('cat-exp-1');
      await expectLater(
        repo.update(yemek, name: 'MARKET', icon: 'x', keywords: []),
        throwsA(isA<DuplicateCategoryName>()),
      );
      // Its own name, in another case, is fine.
      await repo.update(yemek, name: 'YEMEK', icon: 'x', keywords: []);
      expect((await category(yemek)).nameKey, 'yemek');

      // A deleted name can be used again.
      await repo.delete(seedId('cat-exp-6'));
      await add('Elektronik');
    },
  );

  test('Diğer cannot be renamed or deleted', () async {
    await expectLater(
      repo.update(otherExpense, name: 'Başka', icon: 'ellipsis', keywords: []),
      throwsA(isA<StateError>()),
    );
    await expectLater(repo.delete(otherIncome), throwsA(isA<StateError>()));
    // Its icon and keywords can change.
    await repo.update(
      otherExpense,
      name: 'Diğer',
      icon: 'circle',
      keywords: ['çeşitli'],
    );
    final c = await category(otherExpense);
    expect(c.icon, 'circle');
    expect(c.keywords, ['çeşitli']);
    expect(c.deletedAt, isNull);
  });

  test('update and restore bump updatedAt', () async {
    final id = seedId('cat-exp-0');
    final before = await category(id);
    tick();
    await repo.update(
      id,
      name: 'Bakkal',
      icon: 'store',
      color: 0x12864F,
      keywords: ['bakkal'],
    );
    final after = await category(id);
    expect(after.name, 'Bakkal');
    expect(after.nameKey, 'bakkal');
    expect(after.color, 0x12864F);
    expect(after.updatedAt, t);
    expect(after.createdAt, before.createdAt);

    tick();
    await repo.restore(before);
    final back = await category(id);
    expect(back.name, 'Market');
    expect(back.keywords, before.keywords);
    expect(back.updatedAt, t);
  });

  test('delete moves movements, purchases and rules to Diğer and undo moves '
      'them back', () async {
    final id = await repo.add(kind: 'expense', name: 'Kitap', icon: 'book');
    final cardId = await CardsRepo(db).add(
      name: 'Kart',
      bankName: 'Banka',
      theme: 0,
      limitKurus: 1000000,
      debtKurus: 0,
      statementDay: 25,
      dueDay: 5,
    );
    final moves = MovesRepo(db);
    final single = await moves.add(
      EntryDraft(
        kind: EntryKind.expense,
        amountKurus: 5000,
        date: DateTime(2026, 11, 29),
        categoryId: id,
        payment: PaymentRef(PaymentKind.account, cashAccountId),
      ),
    );
    final purchase = await moves.add(
      EntryDraft(
        kind: EntryKind.expense,
        amountKurus: 30000,
        date: DateTime(2026, 11, 28),
        categoryId: id,
        payment: PaymentRef(PaymentKind.card, cardId),
        installments: 3,
      ),
    );
    // A row deleted earlier stays where it was.
    final gone = await moves.add(
      EntryDraft(
        kind: EntryKind.expense,
        amountKurus: 100,
        date: DateTime(2026, 11, 29),
        categoryId: id,
        payment: PaymentRef(PaymentKind.account, cashAccountId),
      ),
    );
    await moves.remove(gone);
    final ruleId = newId();
    await db
        .into(db.recurringRules)
        .insert(
          RecurringRulesCompanion.insert(
            id: Value(ruleId),
            kind: 'expense',
            name: 'Dergi',
            amountKurus: 2000,
            isVariable: false,
            frequency: 'monthly',
            dayOfMonth: const Value(1),
            startDate: DateTime(2026, 11, 1),
            endKind: 'never',
            autoPost: true,
            remind: false,
            accountId: Value(cashAccountId),
            categoryId: id,
            createdAt: t,
            updatedAt: t,
          ),
        );

    Future<Map<String, String?>> categories() async => {
      for (final m in await db.select(db.movements).get())
        'move ${m.id}': m.categoryId,
      for (final p in await db.select(db.installmentPurchases).get())
        'purchase ${p.id}': p.categoryId,
      for (final r in await db.select(db.recurringRules).get())
        'rule ${r.id}': r.categoryId,
    };

    tick();
    final removal = await repo.delete(id);
    expect(removal.category.id, id);
    expect(removal.movementIds, hasLength(4)); // the single + 3 installments
    expect(removal.movementIds, contains(single.id));
    expect(removal.movementIds, isNot(contains(gone.id)));
    expect(removal.purchaseIds, [purchase.id]);
    expect(removal.ruleIds, [ruleId]);
    expect((await category(id)).deletedAt, t);
    final moved = await categories();
    expect(moved['move ${gone.id}'], id);
    moved.remove('move ${gone.id}');
    expect(moved.values.toSet(), {otherExpense});
    expect(moved, hasLength(6));
    final row = await (db.select(
      db.movements,
    )..where((m) => m.id.equals(single.id))).getSingle();
    expect(row.updatedAt, t);
    expect((await repo.watchAll().first).map((c) => c.id), isNot(contains(id)));

    tick();
    await repo.undoDelete(removal);
    expect((await categories()).values.toSet(), {id});
    final back = await category(id);
    expect(back.deletedAt, isNull);
    expect(back.updatedAt, t);
    expect((await repo.watchAll().first).map((c) => c.id), contains(id));
  });
}
