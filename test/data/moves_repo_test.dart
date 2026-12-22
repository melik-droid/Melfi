import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/ids.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/accounts_repo.dart';
import 'package:melfi/data/repos/cards_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/domain/ledger.dart';
import 'package:melfi/domain/wallet_math.dart';
import 'package:melfi/domain/year_month.dart';

import '../support/db.dart';

void main() {
  late AppDatabase db;
  late MovesRepo repo;
  var t = DateTime(2026, 11, 30, 10);

  setUp(() {
    t = DateTime(2026, 11, 30, 10);
    db = testDb(clock: () => t);
    repo = MovesRepo(db);
  });
  tearDown(() => db.close());

  final market = seedId('cat-exp-0');
  final salary = seedId('cat-inc-0');
  final cash = PaymentRef(PaymentKind.account, cashAccountId);

  Future<String> addCard({int statementDay = 25, int debt = 0}) =>
      CardsRepo(db).add(
        name: 'Kart',
        bankName: 'Banka',
        theme: 0,
        limitKurus: 10000000,
        debtKurus: debt,
        statementDay: statementDay,
        dueDay: 5,
      );

  EntryDraft expense({
    int amount = 5000,
    DateTime? date,
    String? note,
    PaymentRef? payment,
    int installments = 1,
  }) => EntryDraft(
    kind: EntryKind.expense,
    amountKurus: amount,
    date: date ?? DateTime(2026, 11, 30),
    note: note,
    categoryId: market,
    payment: payment ?? cash,
    installments: installments,
  );

  Future<List<Movement>> allMoves() => db.select(db.movements).get();
  Future<Movement> move(String id) =>
      (db.select(db.movements)..where((m) => m.id.equals(id))).getSingle();
  Future<InstallmentPurchase> purchase(String id) => (db.select(
    db.installmentPurchases,
  )..where((p) => p.id.equals(id))).getSingle();
  Future<List<Movement>> installments(String purchaseId) =>
      (db.select(db.movements)
            ..where((m) => m.purchaseId.equals(purchaseId))
            ..orderBy([(m) => OrderingTerm(expression: m.installmentNo)]))
          .get();

  test('a deletion has one time, also when a second ends during it', () async {
    // Sync tells a record the user deleted from one that went with its rule by
    // these two being equal.
    final ticking = testDb(clock: () => t = t.add(const Duration(seconds: 1)));
    addTearDown(ticking.close);
    final moves = MovesRepo(ticking);
    Future<void> expectOneTime(EntryRef ref) async {
      final row = await (ticking.select(
        ticking.movements,
      )..where((m) => m.id.equals(ref.id))).getSingle();
      expect(row.deletedAt, isNotNull);
      expect(row.updatedAt, row.deletedAt);
    }

    final removed = await moves.add(expense());
    await moves.remove(removed);
    await expectOneTime(removed);

    // As installments it is another record, and the old one goes.
    final card = await CardsRepo(ticking).add(
      name: 'Kart',
      bankName: 'Banka',
      theme: 0,
      limitKurus: 10000000,
      debtKurus: 0,
      statementDay: 25,
      dueDay: 5,
    );
    final old = await moves.add(expense());
    await moves.replace(
      old,
      expense(payment: PaymentRef(PaymentKind.card, card), installments: 3),
    );
    await expectOneTime(old);
  });

  test('refs compare by value and print their kind', () {
    // Built at run time, so const canonicalisation cannot make them equal.
    final a = String.fromCharCode(0x61);
    expect(MoveRef(a), MoveRef(a));
    expect(identical(MoveRef(a), MoveRef(a)), isFalse);
    expect(MoveRef(a), isNot(PurchaseRef(a)));
    expect(MoveRef(a).toString(), 'move:a');
    expect(PurchaseRef(a).toString(), 'purchase:a');
    expect({PurchaseRef(a), PurchaseRef(a)}, hasLength(1));
  });

  test('an expense from an account', () async {
    final ref = await repo.add(expense(note: '  Migros  '));
    expect(ref, isA<MoveRef>());
    final m = await move(ref.id);
    expect(m.kind, 'expense');
    expect(m.amountKurus, 5000);
    expect(m.date, DateTime(2026, 11, 30));
    expect(m.note, 'Migros');
    expect(m.accountId, cashAccountId);
    expect(m.cardId, isNull);
    expect(m.categoryId, market);
    expect(m.status, 'posted');
    expect(m.createdAt, t);
    expect(m.updatedAt, t);
  });

  test('a blank note is stored as null', () async {
    final ref = await repo.add(expense(note: '   '));
    expect((await move(ref.id)).note, isNull);
  });

  test('income goes to an account; a card expense of one installment is a '
      'single movement', () async {
    final card = await addCard();
    final income = await repo.add(
      EntryDraft(
        kind: EntryKind.income,
        amountKurus: 100,
        date: DateTime(2026, 11, 30),
        categoryId: salary,
        payment: cash,
      ),
    );
    final m = await move(income.id);
    expect(m.kind, 'income');
    expect(m.accountId, cashAccountId);

    final single = await repo.add(
      expense(payment: PaymentRef(PaymentKind.card, card)),
    );
    expect(single, isA<MoveRef>());
    final s = await move(single.id);
    expect(s.cardId, card);
    expect(s.accountId, isNull);
    expect(s.purchaseId, isNull);
  });

  test(
    'an installment purchase writes the purchase and its installments',
    () async {
      final card = await addCard();
      final ref = await repo.add(
        expense(
          amount: 100000,
          date: DateTime(2026, 11, 28),
          note: ' Telefon ',
          payment: PaymentRef(PaymentKind.card, card),
          installments: 3,
        ),
      );
      expect(ref, isA<PurchaseRef>());
      final p = await purchase(ref.id);
      expect(p.cardId, card);
      expect(p.totalKurus, 100000);
      expect(p.installmentCount, 3);
      expect(p.purchaseDate, DateTime(2026, 11, 28));
      expect(p.note, 'Telefon');
      expect(p.categoryId, market);
      expect(p.createdAt, t);

      final rows = await installments(ref.id);
      expect(rows.map((m) => m.amountKurus), [33334, 33333, 33333]);
      expect(rows.map((m) => m.date), [
        DateTime(2026, 12, 25),
        DateTime(2027, 1, 25),
        DateTime(2027, 2, 25),
      ]);
      expect(rows.map((m) => m.installmentNo), [1, 2, 3]);
      expect(rows.map((m) => m.id), [
        installmentId(ref.id, 1),
        installmentId(ref.id, 2),
        installmentId(ref.id, 3),
      ]);
      for (final m in rows) {
        expect(m.kind, 'expense');
        expect(m.cardId, card);
        expect(m.note, 'Telefon');
        expect(m.categoryId, market);
        expect(m.createdAt, t);
        expect(m.updatedAt, t);
      }
    },
  );

  test('cut day 31 clamps from the first cut', () async {
    t = DateTime(2027, 2, 1, 10);
    final card = await addCard(statementDay: 31);
    final ref = await repo.add(
      expense(
        amount: 90000,
        date: DateTime(2027, 1, 31),
        payment: PaymentRef(PaymentKind.card, card),
        installments: 3,
      ),
    );
    final rows = await installments(ref.id);
    expect(rows.map((m) => m.date), [
      DateTime(2027, 1, 31),
      DateTime(2027, 2, 28),
      DateTime(2027, 3, 31),
    ]);
  });

  test('invalid drafts are refused', () async {
    final card = await addCard();
    final onCard = PaymentRef(PaymentKind.card, card);
    final bank = await AccountsRepo(db).add(name: 'Banka', balanceKurus: 0);
    final drafts = <String, Draft>{
      'zero amount': expense(amount: 0),
      'negative amount': expense(amount: -5),
      'tomorrow': expense(date: DateTime(2026, 12, 1)),
      'no installments': expense(payment: onCard, installments: 0),
      '37 installments': expense(payment: onCard, installments: 37),
      'installments from an account': expense(installments: 2),
      'installments on income': EntryDraft(
        kind: EntryKind.income,
        amountKurus: 100,
        date: DateTime(2026, 11, 30),
        categoryId: salary,
        payment: cash,
        installments: 2,
      ),
      'income to a card': EntryDraft(
        kind: EntryKind.income,
        amountKurus: 100,
        date: DateTime(2026, 11, 30),
        categoryId: salary,
        payment: onCard,
      ),
      'transfer to the same account': TransferDraft(
        fromId: bank,
        toId: bank,
        amountKurus: 100,
        date: DateTime(2026, 11, 30),
      ),
      'transfer of nothing': TransferDraft(
        fromId: bank,
        toId: cashAccountId,
        amountKurus: 0,
        date: DateTime(2026, 11, 30),
      ),
      'transfer tomorrow': TransferDraft(
        fromId: bank,
        toId: cashAccountId,
        amountKurus: 100,
        date: DateTime(2026, 12, 1),
      ),
    };
    final existing = await repo.add(expense());
    for (final MapEntry(:key, :value) in drafts.entries) {
      await expectLater(
        repo.add(value),
        throwsA(isA<ArgumentError>()),
        reason: key,
      );
      await expectLater(
        repo.replace(existing, value),
        throwsA(isA<ArgumentError>()),
        reason: 'replace: $key',
      );
    }
    expect(await allMoves(), hasLength(1));
    expect((await move(existing.id)).deletedAt, isNull);
    expect(await db.select(db.installmentPurchases).get(), isEmpty);
  });

  test('an edited movement keeps its id and createdAt', () async {
    final old = await repo.add(expense());
    final before = await move(old.id);
    t = t.add(const Duration(minutes: 5));
    final edit = await repo.replace(old, expense(amount: 700));
    expect(edit.current, old);
    expect(await allMoves(), hasLength(1));
    final after = await move(old.id);
    expect(
      (after.amountKurus, after.createdAt, after.updatedAt),
      (700, before.createdAt, t),
    );
    t = t.add(const Duration(minutes: 1));
    await repo.undoReplace(edit);
    expect((await move(old.id)).updatedAt, t);
    expect((await move(old.id)).copyWith(updatedAt: before.updatedAt), before);
  });

  test('an expense edited into a transfer leaves nothing behind', () async {
    final bank = await AccountsRepo(db).add(name: 'Banka', balanceKurus: 0);
    final old = await repo.add(expense(amount: 5000, note: 'Migros'));
    final before = await move(old.id);
    t = t.add(const Duration(minutes: 5));
    final edit = await repo.replace(
      old,
      TransferDraft(
        fromId: cashAccountId,
        toId: bank,
        amountKurus: 2500,
        date: DateTime(2026, 11, 29),
      ),
    );
    expect(edit.current, old);
    expect(await allMoves(), hasLength(1));
    final after = await move(old.id);
    expect(after.kind, 'transfer');
    expect(after.amountKurus, 2500);
    expect(after.date, DateTime(2026, 11, 29));
    expect(after.categoryId, isNull);
    expect(after.note, isNull);
    expect(after.cardId, isNull);
    expect(after.personalDebtId, isNull);
    expect(after.accountId, cashAccountId);
    expect(after.toAccountId, bank);
    expect(after.createdAt, before.createdAt);
    expect(after.updatedAt, t);

    // Undo puts back every column, including ones set to null or non-null.
    t = t.add(const Duration(minutes: 1));
    await repo.undoReplace(edit);
    final restored = await move(old.id);
    expect(restored.updatedAt, t);
    expect(restored.copyWith(updatedAt: before.updatedAt), before);
  });

  test('a shortened purchase stays shortened', () async {
    final card = await addCard();
    final onCard = PaymentRef(PaymentKind.card, card);
    final old = await repo.add(
      expense(amount: 60000, note: 'Telefon', payment: onCard, installments: 6),
    );
    t = t.add(const Duration(minutes: 5));
    final edit = await repo.replace(
      old,
      expense(amount: 10000, payment: onCard, installments: 3),
    );
    expect(edit.current, old);
    final p = await purchase(old.id);
    expect((p.installmentCount, p.totalKurus, p.note), (3, 10000, null));
    final rows = await installments(old.id);
    expect(rows, hasLength(3));
    expect(await allMoves(), hasLength(3));
    expect(rows.map((m) => m.installmentNo), [1, 2, 3]);
    expect(rows.fold<int>(0, (s, m) => s + m.amountKurus), 10000);

    await repo.remove(old);
    await repo.restore(old);
    final afterRestore = await installments(old.id);
    expect(afterRestore.where((m) => m.deletedAt == null), hasLength(3));

    // Fresh edit undone brings back all 6 rows with their old ids and amounts.
    final fresh = await repo.add(
      expense(amount: 60000, note: 'Laptop', payment: onCard, installments: 6),
    );
    final beforePurchase = await purchase(fresh.id);
    final beforeRows = await installments(fresh.id);
    t = t.add(const Duration(minutes: 5));
    final freshEdit = await repo.replace(
      fresh,
      expense(amount: 10000, payment: onCard, installments: 3),
    );
    t = t.add(const Duration(minutes: 1));
    await repo.undoReplace(freshEdit);
    final restoredPurchase = await purchase(fresh.id);
    expect(restoredPurchase.updatedAt, t);
    expect(
      restoredPurchase.copyWith(updatedAt: beforePurchase.updatedAt),
      beforePurchase,
    );
    final restoredRows = await installments(fresh.id);
    expect(restoredRows, hasLength(6));
    expect(
      restoredRows.map((m) => m.id).toList(),
      beforeRows.map((m) => m.id).toList(),
    );
    expect(
      restoredRows.map((m) => m.amountKurus).toList(),
      beforeRows.map((m) => m.amountKurus).toList(),
    );
    for (var i = 0; i < 6; i++) {
      expect(restoredRows[i].updatedAt, t);
      expect(
        restoredRows[i].copyWith(updatedAt: beforeRows[i].updatedAt),
        beforeRows[i],
      );
    }
  });

  test('a lengthened purchase from before keeps its rows', () async {
    final card = await addCard();
    final onCard = PaymentRef(PaymentKind.card, card);
    const pid = 'legacy-purchase';
    final t0 = t;
    await db
        .into(db.installmentPurchases)
        .insert(
          InstallmentPurchasesCompanion.insert(
            id: const Value(pid),
            cardId: card,
            categoryId: market,
            totalKurus: 20000,
            installmentCount: 2,
            purchaseDate: DateTime(2026, 11, 30),
            createdAt: t0,
            updatedAt: t0,
          ),
        );
    for (final (id, no, date) in [
      ('old-1', 1, DateTime(2026, 12, 25)),
      ('old-2', 2, DateTime(2027, 1, 25)),
    ]) {
      await db
          .into(db.movements)
          .insert(
            MovementsCompanion.insert(
              id: Value(id),
              kind: 'expense',
              amountKurus: 10000,
              date: date,
              categoryId: Value(market),
              cardId: Value(card),
              purchaseId: const Value(pid),
              installmentNo: Value(no),
              createdAt: t0,
              updatedAt: t0,
            ),
          );
    }
    final beforePurchase = await purchase(pid);
    final beforeRows = await installments(pid);

    t = t.add(const Duration(minutes: 5));
    final edit = await repo.replace(
      const PurchaseRef(pid),
      expense(amount: 30000, note: 'Yeni', payment: onCard, installments: 3),
    );
    expect(edit.current, const PurchaseRef(pid));
    final rows = await installments(pid);
    expect(rows.map((m) => m.id), ['old-1', 'old-2', installmentId(pid, 3)]);
    expect(rows.map((m) => m.installmentNo), [1, 2, 3]);
    expect(rows.map((m) => m.amountKurus), [10000, 10000, 10000]);
    expect(rows.every((m) => m.createdAt == t0 && m.updatedAt == t), isTrue);

    // Undo deletes the inserted 3rd row for good and clears the added note.
    t = t.add(const Duration(minutes: 1));
    await repo.undoReplace(edit);
    expect(await allMoves(), hasLength(2));
    final restoredPurchase = await purchase(pid);
    expect(restoredPurchase.note, isNull);
    expect(
      restoredPurchase.copyWith(updatedAt: beforePurchase.updatedAt),
      beforePurchase,
    );
    final restoredRows = await installments(pid);
    expect(restoredRows.map((m) => m.id), ['old-1', 'old-2']);
    for (var i = 0; i < 2; i++) {
      expect(restoredRows[i].note, isNull);
      expect(restoredRows[i].updatedAt, t);
      expect(
        restoredRows[i].copyWith(updatedAt: beforeRows[i].updatedAt),
        beforeRows[i],
      );
    }
  });

  test('replace keeps createdAt and swaps rows', () async {
    final card = await addCard();
    final t0 = t;
    final old = await repo.add(expense());
    t = t.add(const Duration(minutes: 5));
    final t1 = t;
    final edit = await repo.replace(
      old,
      expense(
        amount: 30000,
        payment: PaymentRef(PaymentKind.card, card),
        installments: 3,
      ),
    );
    final added = edit.current;
    expect(added, isA<PurchaseRef>());
    final gone = await move(old.id);
    expect(gone.deletedAt, t1);
    expect(gone.updatedAt, t1);
    final p = await purchase(added.id);
    expect(p.createdAt, t0);
    expect(p.updatedAt, t1);
    final rows = await installments(added.id);
    expect(rows, hasLength(3));
    for (final m in rows) {
      expect(m.createdAt, t0);
      expect(m.updatedAt, t1);
    }

    // And back to a single expense: the purchase and its rows go.
    t = t.add(const Duration(minutes: 5));
    final singleEdit = await repo.replace(added, expense(amount: 700));
    final single = singleEdit.current;
    expect(single, isA<MoveRef>());
    expect((await purchase(added.id)).deletedAt, t);
    for (final m in await installments(added.id)) {
      expect(m.deletedAt, t);
    }
    expect((await move(single.id)).createdAt, t0);
  });

  test('undoReplace brings the old back and removes the new', () async {
    final card = await addCard();
    final old = await repo.add(
      expense(
        amount: 30000,
        payment: PaymentRef(PaymentKind.card, card),
        installments: 3,
      ),
    );
    t = t.add(const Duration(minutes: 1));
    final edit = await repo.replace(old, expense(amount: 700));
    t = t.add(const Duration(minutes: 1));
    await repo.undoReplace(edit);

    final p = await purchase(old.id);
    expect(p.deletedAt, isNull);
    expect(p.updatedAt, t);
    for (final m in await installments(old.id)) {
      expect(m.deletedAt, isNull);
      expect(m.updatedAt, t);
    }
    final m = await move(edit.current.id);
    expect(m.deletedAt, t);
    expect(m.updatedAt, t);
  });

  test('remove and restore a purchase with its installments', () async {
    final card = await addCard();
    final ref = await repo.add(
      expense(
        amount: 30000,
        payment: PaymentRef(PaymentKind.card, card),
        installments: 3,
      ),
    );
    t = t.add(const Duration(minutes: 1));
    await repo.remove(ref);
    expect((await purchase(ref.id)).deletedAt, t);
    final removed = await installments(ref.id);
    expect(removed.map((m) => m.deletedAt), [t, t, t]);
    expect(await repo.watchPurchases().first, isEmpty);
    expect(await repo.watchInstallments().first, isEmpty);

    t = t.add(const Duration(minutes: 1));
    await repo.restore(ref);
    expect((await purchase(ref.id)).deletedAt, isNull);
    expect((await purchase(ref.id)).updatedAt, t);
    final back = await installments(ref.id);
    expect(back.map((m) => m.deletedAt), [null, null, null]);
    expect(back.map((m) => m.updatedAt), [t, t, t]);
    expect(await repo.watchPurchases().first, hasLength(1));
    expect(await repo.watchInstallments().first, hasLength(3));
  });

  test('remove and restore a single movement', () async {
    final ref = await repo.add(expense());
    expect(await repo.watchMove(ref.id).first, isNotNull);
    t = t.add(const Duration(minutes: 1));
    await repo.remove(ref);
    expect((await move(ref.id)).deletedAt, t);
    expect(await repo.watchMove(ref.id).first, isNull);
    t = t.add(const Duration(minutes: 1));
    await repo.restore(ref);
    final m = await move(ref.id);
    expect(m.deletedAt, isNull);
    expect(m.updatedAt, t);
  });

  test('a transfer is one row between two accounts', () async {
    final bank = await AccountsRepo(db).add(name: 'Banka', balanceKurus: 0);
    final ref = await repo.add(
      TransferDraft(
        fromId: bank,
        toId: cashAccountId,
        amountKurus: 2500,
        date: DateTime(2026, 11, 30),
      ),
    );
    expect(ref, isA<MoveRef>());
    final rows = await allMoves();
    expect(rows, hasLength(1));
    final m = rows.single;
    expect(m.id, ref.id);
    expect(m.kind, 'transfer');
    expect(m.accountId, bank);
    expect(m.toAccountId, cashAccountId);
    expect(m.amountKurus, 2500);
    expect(m.categoryId, isNull);
    expect(m.cardId, isNull);
    expect(m.createdAt, t);
  });

  test('an edit on the opening day does not change the balance', () async {
    final accounts = AccountsRepo(db);
    final id = await accounts.add(name: 'Banka', balanceKurus: 0);
    final bank = PaymentRef(PaymentKind.account, id);
    t = DateTime(2026, 11, 30, 11);
    final ref = await repo.add(expense(amount: 1000, payment: bank));
    t = DateTime(2026, 11, 30, 12);
    await accounts.correctBalance(id, 50000);

    Future<int> balance() async {
      final a = await (db.select(
        db.accounts,
      )..where((a) => a.id.equals(id))).getSingle();
      return accountBalance(a, await allMoves(), today: t);
    }

    expect(await balance(), 50000);
    t = DateTime(2026, 11, 30, 13);
    await repo.replace(ref, expense(amount: 9000, payment: bank));
    expect(await balance(), 50000);
  });

  test('card debt counts the purchase total once', () async {
    final id = await addCard(debt: 20000);
    // Dated on the card's opening day, entered after the opening.
    await repo.add(
      expense(
        amount: 100000,
        date: DateTime(2026, 11, 30),
        payment: PaymentRef(PaymentKind.card, id),
        installments: 3,
      ),
    );
    final c = await (db.select(
      db.cards,
    )..where((c) => c.id.equals(id))).getSingle();
    final moves = await allMoves();
    final purchases = await db.select(db.installmentPurchases).get();
    expect(cardDebt(c, moves, purchases, today: t), 120000);
    // Months later, with every installment's cut passed, still once.
    expect(cardDebt(c, moves, purchases, today: DateTime(2027, 3, 1)), 120000);
    for (final a in await db.select(db.accounts).get()) {
      expect(accountBalance(a, moves, today: t), a.openingBalanceKurus);
    }
  });

  group('reads', () {
    late String card;
    late String bank;

    // Today is 10 Nov 2026; the card cuts on the 25th.
    Future<void> fixture() async {
      t = DateTime(2026, 11, 10, 10);
      card = await addCard();
      bank = await AccountsRepo(db).add(name: 'Banka', balanceKurus: 0);
      await repo.add(expense(amount: 100, date: DateTime(2026, 10, 3)));
      await repo.add(
        EntryDraft(
          kind: EntryKind.income,
          amountKurus: 900000,
          date: DateTime(2026, 11, 1),
          categoryId: salary,
          payment: PaymentRef(PaymentKind.account, bank),
        ),
      );
      await repo.add(expense(amount: 200, date: DateTime(2026, 11, 9)));
      // Cuts 25 Nov (later this month) and 25 Dec (next month).
      await repo.add(
        expense(
          amount: 6000,
          date: DateTime(2026, 11, 5),
          payment: PaymentRef(PaymentKind.card, card),
          installments: 2,
        ),
      );
      await repo.add(
        TransferDraft(
          fromId: bank,
          toId: cashAccountId,
          amountKurus: 5000,
          date: DateTime(2026, 11, 8),
        ),
      );
      final deleted = await repo.add(
        expense(amount: 400, date: DateTime(2026, 11, 9)),
      );
      await repo.remove(deleted);
      // A future single expense and a pending row, written directly: the
      // repository refuses both.
      for (final (date, status) in [
        (DateTime(2026, 11, 20), 'posted'),
        (DateTime(2026, 11, 2), 'pending'),
      ]) {
        await db
            .into(db.movements)
            .insert(
              MovementsCompanion.insert(
                kind: 'expense',
                amountKurus: 800,
                date: date,
                accountId: Value(cashAccountId),
                categoryId: Value(market),
                status: Value(status),
                createdAt: t,
                updatedAt: t,
              ),
            );
      }
    }

    test('month totals follow the shown rule', () async {
      await fixture();
      final today = DateTime(2026, 11, 10);
      final shown = (await allMoves()).where((m) => isShown(m, today));
      final byMonth = <YearMonth, List<Movement>>{};
      for (final m in shown) {
        byMonth.putIfAbsent(YearMonth.of(m.date), () => []).add(m);
      }
      final expected = {
        for (final MapEntry(:key, :value) in byMonth.entries)
          key: totalsOf(value),
      };

      final totals = await repo.watchMonthTotals(t).first;
      Map<YearMonth, (int, int)> plain(Map<YearMonth, MonthTotals> m) => {
        for (final MapEntry(:key, :value) in m.entries)
          key: (value.income, value.expense),
      };
      expect(plain(totals), plain(expected));
      expect(plain(totals), {
        YearMonth(2026, 10): (0, 100),
        YearMonth(2026, 11): (900000, 3200),
      });
    });

    test('watchMonth returns only that month', () async {
      await fixture();
      final nov = await repo.watchMonth(YearMonth(2026, 11)).first;
      expect(
        nov.every((m) => YearMonth.of(m.date) == YearMonth(2026, 11)),
        isTrue,
      );
      // income, expense, installment 1, transfer, the future expense; not the
      // deleted or the pending row.
      expect(nov, hasLength(5));
      final dec = await repo.watchMonth(YearMonth(2026, 12)).first;
      expect(dec.map((m) => m.installmentNo), [2]);
      expect(await repo.watchMonth(YearMonth(2026, 10)).first, hasLength(1));
      expect(await repo.watchAll().first, hasLength(7));
    });
  });

  test(
    'a card payment lowers the balance and the debt, and is no expense',
    () async {
      t = DateTime(2026, 11, 20, 9);
      final card = await addCard(debt: 100000);
      t = DateTime(2026, 11, 30, 10);
      final ref = await repo.add(
        CardPaymentDraft(
          accountId: cashAccountId,
          cardId: card,
          amountKurus: 30000,
          date: DateTime(2026, 11, 30),
        ),
      );
      final m = await move(ref.id);
      expect(m.kind, 'card_payment');
      expect(m.accountId, cashAccountId);
      expect(m.cardId, card);
      expect(m.categoryId, isNull);

      final today = DateTime(2026, 11, 30);
      final c = (await db.select(db.cards).get()).single;
      expect(cardDebt(c, await allMoves(), const [], today: today), 70000);
      final account = await (db.select(
        db.accounts,
      )..where((a) => a.id.equals(cashAccountId))).getSingle();
      expect(
        accountBalance(account, await allMoves(), today: today),
        account.openingBalanceKurus - 30000,
      );
      expect(totalsOf(await allMoves()).expense, 0);
      expect(totalsOf(await allMoves()).income, 0);
    },
  );

  test('editing a payment keeps its createdAt; delete and restore', () async {
    t = DateTime(2026, 11, 20, 9);
    final card = await addCard(debt: 100000);
    final draft = CardPaymentDraft(
      accountId: cashAccountId,
      cardId: card,
      amountKurus: 30000,
      date: DateTime(2026, 11, 20),
    );
    final old = await repo.add(draft);
    t = DateTime(2026, 11, 30, 10);
    final edit = await repo.replace(
      old,
      CardPaymentDraft(
        accountId: cashAccountId,
        cardId: card,
        amountKurus: 40000,
        date: DateTime(2026, 11, 20),
      ),
    );
    expect(edit.current, old);
    expect((await move(old.id)).createdAt, DateTime(2026, 11, 20, 9));
    expect((await move(old.id)).deletedAt, isNull);
    expect((await move(old.id)).amountKurus, 40000);
    await repo.remove(old);
    expect((await move(old.id)).deletedAt, isNotNull);
    await repo.restore(old);
    expect((await move(old.id)).deletedAt, isNull);
  });

  test('a debt payment goes from an account to a person', () async {
    await db
        .into(db.personalDebts)
        .insert(
          PersonalDebtsCompanion.insert(
            id: const Value('ali'),
            personName: 'Ali',
            totalKurus: 50000,
            createdAt: t,
            updatedAt: t,
          ),
        );
    final ref = await repo.add(
      DebtPaymentDraft(
        accountId: cashAccountId,
        debtId: 'ali',
        amountKurus: 10000,
        date: DateTime(2026, 11, 30),
      ),
    );
    final m = await move(ref.id);
    expect(m.kind, 'debt_payment');
    expect(m.accountId, cashAccountId);
    expect(m.personalDebtId, 'ali');
    expect(m.cardId, isNull);

    // A removed debt still names its payments.
    await db
        .update(db.personalDebts)
        .write(PersonalDebtsCompanion(deletedAt: Value(t)));
    expect((await repo.watchNames().first)['ali'], 'Ali');
  });

  test('payments need a positive amount and a date up to today', () async {
    final card = await addCard();
    for (final draft in <Draft>[
      CardPaymentDraft(
        accountId: cashAccountId,
        cardId: card,
        amountKurus: 0,
        date: DateTime(2026, 11, 30),
      ),
      DebtPaymentDraft(
        accountId: cashAccountId,
        debtId: 'ali',
        amountKurus: 100,
        date: DateTime(2026, 12, 1),
      ),
    ]) {
      await expectLater(repo.add(draft), throwsArgumentError);
    }
    expect(await allMoves(), isEmpty);
  });

  test('names include archived cards and accounts', () async {
    final card = await addCard();
    final accounts = AccountsRepo(db);
    final bank = await accounts.add(name: 'Eski hesap', balanceKurus: 0);
    await accounts.archive(bank);
    await CardsRepo(db).archive(card);
    final names = await repo.watchNames().first;
    expect(names, {cashAccountId: 'Nakit', bank: 'Eski hesap', card: 'Kart'});
  });
}
