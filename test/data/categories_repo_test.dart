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
        repo.update(
          yemek,
          name: 'MARKET',
          icon: 'x',
          keywords: [],
          monthlyLimitKurus: null,
        ),
        throwsA(isA<DuplicateCategoryName>()),
      );
      // Its own name, in another case, is fine.
      await repo.update(
        yemek,
        name: 'YEMEK',
        icon: 'x',
        keywords: [],
        monthlyLimitKurus: null,
      );
      expect((await category(yemek)).nameKey, 'yemek');

      // A deleted name can be used again.
      await repo.delete(seedId('cat-exp-6'));
      await add('Elektronik');
    },
  );

  test('Diğer cannot be renamed or deleted', () async {
    await expectLater(
      repo.update(
        otherExpense,
        name: 'Başka',
        icon: 'ellipsis',
        keywords: [],
        monthlyLimitKurus: null,
      ),
      throwsA(isA<StateError>()),
    );
    await expectLater(repo.delete(otherIncome), throwsA(isA<StateError>()));
    // Its icon and keywords can change.
    await repo.update(
      otherExpense,
      name: 'Diğer',
      icon: 'circle',
      keywords: ['çeşitli'],
      monthlyLimitKurus: null,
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
      monthlyLimitKurus: null,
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

    final created = t;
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
    expect(row.updatedAt, created, reason: 'nobody edited the record');
    expect((await repo.watchAll().first).map((c) => c.id), isNot(contains(id)));

    tick();
    await repo.undoDelete(removal);
    expect((await categories()).values.toSet(), {id});
    final back = await category(id);
    expect(back.deletedAt, isNull);
    expect(back.updatedAt, t);
    expect((await repo.watchAll().first).map((c) => c.id), contains(id));
  });

  test('add keeps an optional monthly limit', () async {
    final id = await repo.add(
      kind: 'expense',
      name: 'Kırtasiye',
      icon: 'pencil',
      monthlyLimitKurus: 150000,
    );
    expect((await category(id)).monthlyLimitKurus, 150000);
    final bare = await repo.add(kind: 'expense', name: 'Evcil', icon: 'tag');
    expect((await category(bare)).monthlyLimitKurus, isNull);
  });

  test('update writes the limit it is given', () async {
    final id = await repo.add(
      kind: 'expense',
      name: 'Kırtasiye',
      icon: 'pencil',
      monthlyLimitKurus: 150000,
    );
    Future<void> save(int? limit) => repo.update(
      id,
      name: 'Kırtasiye',
      icon: 'pencil',
      keywords: const [],
      monthlyLimitKurus: limit,
    );
    await save(200000);
    expect((await category(id)).monthlyLimitKurus, 200000);
    await save(null);
    expect((await category(id)).monthlyLimitKurus, isNull);
  });

  test('setLimit sets, changes, clears and is undone by restore', () async {
    final market = seedId('cat-exp-0');
    final before = await category(market);
    expect(before.monthlyLimitKurus, isNull);

    tick();
    await repo.setLimit(market, 800000);
    final set = await category(market);
    expect(set.monthlyLimitKurus, 800000);
    expect(set.updatedAt, t);
    expect(set.name, before.name);
    expect(set.keywords, before.keywords);

    await repo.setLimit(market, 850000);
    expect((await category(market)).monthlyLimitKurus, 850000);
    await repo.setLimit(market, null);
    expect((await category(market)).monthlyLimitKurus, isNull);

    tick();
    await repo.restore(set);
    final back = await category(market);
    expect(back.monthlyLimitKurus, 800000);
    expect(back.updatedAt, t);
  });

  test('Diğer takes a limit', () async {
    await repo.setLimit(otherExpense, 100000);
    expect((await category(otherExpense)).monthlyLimitKurus, 100000);
  });

  test('a limit of zero or less and any limit on income are refused', () async {
    final market = seedId('cat-exp-0');
    for (final bad in [0, -1]) {
      await expectLater(repo.setLimit(market, bad), throwsArgumentError);
      await expectLater(
        repo.add(
          kind: 'expense',
          name: 'Yeni $bad',
          icon: 'tag',
          monthlyLimitKurus: bad,
        ),
        throwsArgumentError,
      );
      await expectLater(
        repo.update(
          market,
          name: 'Market',
          icon: 'tag',
          keywords: const [],
          monthlyLimitKurus: bad,
        ),
        throwsArgumentError,
      );
    }
    await expectLater(repo.setLimit(otherIncome, 100), throwsArgumentError);
    await expectLater(
      repo.add(
        kind: 'income',
        name: 'Kira geliri',
        icon: 'tag',
        monthlyLimitKurus: 100,
      ),
      throwsArgumentError,
    );
    await expectLater(
      repo.update(
        otherIncome,
        name: 'Diğer',
        icon: 'tag',
        keywords: const [],
        monthlyLimitKurus: 100,
      ),
      throwsArgumentError,
    );
    // Clearing an income category's absent limit is no limit at all.
    await repo.setLimit(otherIncome, null);
    expect((await category(otherIncome)).monthlyLimitKurus, isNull);
    expect((await category(market)).monthlyLimitKurus, isNull);
    expect(await db.select(db.categories).get(), hasLength(15));
  });

  test('a deleted category takes its limit away and back', () async {
    final market = seedId('cat-exp-0');
    await repo.setLimit(market, 800000);
    final removal = await repo.delete(market);
    final live = await repo.watchAll().first;
    expect(live.map((c) => c.id), isNot(contains(market)));
    expect(
      live.singleWhere((c) => c.id == otherExpense).monthlyLimitKurus,
      isNull,
    );
    await repo.undoDelete(removal);
    expect((await category(market)).monthlyLimitKurus, 800000);
  });
}
