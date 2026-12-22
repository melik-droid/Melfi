import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/accounts_repo.dart';
import 'package:melfi/data/repos/cards_repo.dart';
import 'package:melfi/data/repos/debts_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/recurring_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/domain/debts.dart';
import 'package:melfi/domain/wallet_math.dart';

import '../support/db.dart';

void main() {
  late AppDatabase db;
  late DebtsRepo repo;
  late RecurringRepo rules;
  var now = DateTime(2026, 11, 30, 10);

  setUp(() {
    now = DateTime(2026, 11, 30, 10);
    db = testDb(clock: () => now);
    repo = DebtsRepo(db);
    rules = RecurringRepo(db);
  });
  tearDown(() => db.close());

  final cash = PaymentRef(PaymentKind.account, cashAccountId);

  LoanDraft draft({
    String name = 'İhtiyaç kredisi',
    int amount = 345000,
    int total = 24,
    int paid = 8,
    int day = 25,
    PaymentRef? payment,
    bool todayCounted = true,
    int? writtenSeen,
  }) => LoanDraft(
    name: name,
    bankName: 'Ziraat',
    installmentKurus: amount,
    totalCount: total,
    paidCount: paid,
    paymentDay: day,
    payment: payment ?? cash,
    todayCounted: todayCounted,
    writtenSeen: writtenSeen,
  );

  Future<Loan> loan(String id) =>
      (db.select(db.loans)..where((l) => l.id.equals(id))).getSingle();
  Future<RecurringRule> ruleOf(String loanId) => (db.select(
    db.recurringRules,
  )..where((r) => r.loanId.equals(loanId))).getSingle();
  Future<List<Movement>> rows() async {
    final all = await db.select(db.movements).get();
    return all..sort((a, b) => a.date.compareTo(b.date));
  }

  Future<List<Movement>> live() async =>
      (await rows()).where((m) => m.deletedAt == null).toList();
  Future<LoanState> state(String id) async =>
      loanState(await loan(id), await rows());

  Future<int> run(DateTime day) {
    now = day;
    return rules.generate(day);
  }

  test('a loan is a row and a monthly rule for what is left', () async {
    final id = await repo.addLoan(draft());
    final row = await loan(id);
    expect(row.name, 'İhtiyaç kredisi');
    expect(row.bankName, 'Ziraat');
    expect(row.installmentKurus, 345000);
    expect((row.totalCount, row.paidAtStart, row.paymentDay), (24, 8, 25));
    expect(row.accountId, cashAccountId);

    final rule = await ruleOf(id);
    expect(rule.kind, 'expense');
    expect(rule.name, 'İhtiyaç kredisi');
    expect(rule.frequency, 'monthly');
    expect(rule.dayOfMonth, 25);
    expect((rule.endKind, rule.endCount), ('count', 16));
    expect((rule.autoPost, rule.isVariable), (true, false));
    expect(rule.categoryId, seedId('cat-exp-10'));
    expect(await rows(), isEmpty);
  });

  test('each installment is written once and counted as paid', () async {
    final id = await repo.addLoan(draft());
    expect(await run(DateTime(2026, 12, 25, 9)), 1);
    final m = (await rows()).single;
    expect((m.kind, m.status, m.loanId), ('expense', 'posted', id));
    expect(m.amountKurus, 345000);
    expect(m.note, 'İhtiyaç kredisi');
    expect((await state(id)).paid, 9);
    expect((await state(id)).leftKurus, 15 * 345000);

    expect(await run(DateTime(2027, 3, 26, 9)), 3);
    expect(await run(DateTime(2027, 3, 26, 9)), 0);
    expect((await state(id)).paid, 12);
  });

  test(
    'on the payment day, an already counted installment is skipped',
    () async {
      await repo.addLoan(draft(day: 30));
      expect(await rows(), isEmpty);
      expect(await run(DateTime(2026, 12, 30, 9)), 1);
    },
  );

  test(
    'on the payment day, an uncounted installment is written at once',
    () async {
      await repo.addLoan(draft(day: 30, todayCounted: false));
      expect((await rows()).single.date, DateTime(2026, 11, 30));
    },
  );

  test('the last installment closes the loan', () async {
    final id = await repo.addLoan(
      draft(total: 3, paid: 2, day: 30, todayCounted: false),
    );
    expect((await state(id)).closed, isTrue);
    expect(await run(DateTime(2027, 2, 28, 9)), 0);
    expect(await rows(), hasLength(1));
  });

  test('a deleted installment is owed again and written at the end', () async {
    final id = await repo.addLoan(
      draft(total: 3, paid: 1, day: 30, todayCounted: false),
    );
    expect(await run(DateTime(2026, 12, 30, 9)), 1);
    expect((await state(id)).closed, isTrue);
    final last = MoveRef((await rows()).last.id);
    final moves = MovesRepo(db);
    await moves.remove(last);
    expect((await state(id)).paid, 2);
    expect((await rules.watchWritten().first).values.single, 1);

    expect(await run(DateTime(2027, 1, 30, 9)), 1);
    expect((await state(id)).paid, 3);
    expect(await run(DateTime(2027, 3, 30, 9)), 0);
    expect(await live(), hasLength(2));
  });

  test('undoing a delete adds nothing', () async {
    final id = await repo.addLoan(
      draft(total: 3, paid: 2, day: 30, todayCounted: false),
    );
    final moves = MovesRepo(db);
    final ref = MoveRef((await rows()).single.id);
    await moves.remove(ref);
    await moves.restore(ref);
    expect((await state(id)).closed, isTrue);
    expect(await run(DateTime(2027, 1, 30, 9)), 0);
  });

  test('an edited installment stays the loan’s, and undo too', () async {
    final id = await repo.addLoan(draft(day: 30, todayCounted: false));
    final moves = MovesRepo(db);
    final old = MoveRef((await rows()).single.id);
    final edit = await moves.replace(
      old,
      EntryDraft(
        kind: EntryKind.expense,
        amountKurus: 100000,
        date: DateTime(2026, 11, 30),
        categoryId: seedId('cat-exp-10'),
        payment: cash,
      ),
    );
    expect(edit.current, old);
    expect(await rows(), hasLength(1));
    final edited = (await live()).single;
    expect(
      (edited.id, edited.loanId, edited.amountKurus),
      (old.id, id, 100000),
    );
    expect((await state(id)).paid, 9);
    expect(await run(DateTime(2026, 11, 30, 23)), 0);
    await moves.undoReplace(edit);
    final back = (await live()).single;
    expect((back.id, back.loanId, back.amountKurus), (old.id, id, 345000));
    expect((await state(id)).paid, 9);
  });

  test('editing changes what is left', () async {
    final id = await repo.addLoan(draft(day: 30, todayCounted: false));
    await repo.updateLoan(id, draft(amount: 400000, paid: 12, day: 30));
    final row = await loan(id);
    // One record is written, so eleven were paid before it.
    expect((row.installmentKurus, row.paidAtStart), (400000, 11));
    expect((await ruleOf(id)).endCount, 13);
    expect((await state(id)).paid, 12);
    expect(await rows(), hasLength(1));
    expect(await run(DateTime(2026, 12, 30, 9)), 1);
    expect((await rows()).last.amountKurus, 400000);
  });

  test('a new day after this month’s installment starts next month', () async {
    final id = await repo.addLoan(draft(day: 5));
    expect(await run(DateTime(2026, 12, 5, 9)), 1);
    now = DateTime(2026, 12, 10, 9);
    await repo.updateLoan(id, draft(day: 20, paid: 9));
    expect(await run(DateTime(2026, 12, 20, 9)), 0);
    expect(await run(DateTime(2027, 1, 20, 9)), 1);
  });

  test('a new day after the old one passed starts next month', () async {
    now = DateTime(2026, 11, 10, 9);
    final id = await repo.addLoan(draft(day: 5));
    await repo.updateLoan(id, draft(day: 20));
    expect(await run(DateTime(2026, 11, 20, 9)), 0);
    expect(await run(DateTime(2026, 12, 20, 9)), 1);
  });

  test('moving the day to today writes it only when not counted', () async {
    final id = await repo.addLoan(draft(day: 25));
    now = DateTime(2026, 12, 20, 9);
    final written = await repo.updateLoan(
      id,
      draft(day: 20, todayCounted: false),
    );
    expect(written, hasLength(1));
    expect((await state(id)).paid, 9);
  });

  test('undo of an edit takes back what it wrote', () async {
    final id = await repo.addLoan(draft(day: 25));
    now = DateTime(2026, 12, 20, 9);
    final before = await loan(id);
    final beforeRule = await ruleOf(id);
    final written = await repo.updateLoan(
      id,
      draft(day: 20, amount: 1, todayCounted: false),
    );
    await repo.restoreLoan(before, beforeRule, remove: written);
    expect(await live(), isEmpty);
    expect((await loan(id)).installmentKurus, 345000);
    expect((await ruleOf(id)).dayOfMonth, 25);
    expect(await run(DateTime(2026, 12, 25, 9)), 1);
  });

  test('a form left open across an installment keeps the paid count', () async {
    now = DateTime(2026, 11, 24, 9);
    final id = await repo.addLoan(draft());
    // The form opens showing 8 paid and nothing written; the day turns.
    await run(DateTime(2026, 11, 25, 9));
    await repo.updateLoan(id, draft(name: 'Yeni ad', writtenSeen: 0));
    expect((await loan(id)).paidAtStart, 8);
    expect((await state(id)).paid, 9);
    await run(DateTime(2029, 1, 31, 9));
    expect(await live(), hasLength(16));
    expect((await state(id)).paid, 24);
  });

  test('the same with nothing paid before saves', () async {
    now = DateTime(2026, 11, 24, 9);
    final id = await repo.addLoan(draft(paid: 0));
    await run(DateTime(2026, 11, 25, 9));
    await repo.updateLoan(id, draft(paid: 0, writtenSeen: 0));
    expect((await state(id)).paid, 1);
  });

  test('an old form cannot push the paid count past the total', () async {
    now = DateTime(2026, 11, 24, 9);
    final id = await repo.addLoan(draft());
    await run(DateTime(2026, 11, 25, 9));
    await expectLater(
      repo.updateLoan(id, draft(paid: 24, writtenSeen: 0)),
      throwsArgumentError,
    );
    expect((await loan(id)).paidAtStart, 8);
  });

  group('a loan changed before the app wrote what was due', () {
    late String id;
    setUp(() async {
      id = await repo.addLoan(draft(day: 5, total: 10));
      now = DateTime(2026, 12, 10, 9);
    });

    Future<List<(DateTime, int)>> ledger() async => [
      for (final m in await live()) (m.date, m.amountKurus),
    ];
    final dec5 = (DateTime(2026, 12, 5), 345000);

    test('edited: the installment is written, and stays on undo', () async {
      final (before, beforeRule) = (await loan(id), await ruleOf(id));
      final written = await repo.updateLoan(
        id,
        draft(day: 5, total: 10, amount: 400000, writtenSeen: 0),
      );
      expect(written, isEmpty);
      expect(await ledger(), [dec5]);
      expect((await state(id)).paid, 9);

      await repo.restoreLoan(before, beforeRule, remove: written);
      expect(await ledger(), [dec5]);
      await run(DateTime(2027, 6, 1, 9));
      expect(await ledger(), [dec5, (DateTime(2027, 1, 5), 345000)]);
    });

    test('moved to today: December has its installment already', () async {
      final written = await repo.updateLoan(
        id,
        draft(day: 10, total: 10, todayCounted: false),
      );
      expect(written, isEmpty);
      expect(await ledger(), [dec5]);
      // The user said 8 were paid, without this one.
      expect((await state(id)).paid, 9);
      await run(DateTime(2027, 6, 1, 9));
      expect(await live(), hasLength(2));
    });

    test('removed: the installment stays', () async {
      await repo.removeLoan(id);
      expect(await ledger(), [dec5]);
      await repo.undoRemoveLoan(id);
      expect(await run(now), 0);
    });
  });

  test('a moved day stays settled when the loan is saved again', () async {
    now = DateTime(2026, 11, 10, 9);
    final id = await repo.addLoan(draft(day: 5));
    await repo.updateLoan(id, draft(day: 20));
    now = DateTime(2026, 11, 20, 9);
    final written = await repo.updateLoan(
      id,
      draft(day: 20, todayCounted: false),
    );
    expect(written, isEmpty);
    expect(await run(DateTime(2026, 12, 20, 9)), 1);
  });

  test('a debt cannot owe less than what was paid through the app', () async {
    final id = await repo.addDebt(personName: 'Ali', totalKurus: 100000);
    await MovesRepo(db).add(
      DebtPaymentDraft(
        accountId: cashAccountId,
        debtId: id,
        amountKurus: 60000,
        date: DateTime(2026, 11, 30),
      ),
    );
    for (final (total, before) in [(50000, 0), (100000, 50000)]) {
      await expectLater(
        repo.updateDebt(
          id,
          personName: 'Ali',
          totalKurus: total,
          paidKurus: before,
        ),
        throwsArgumentError,
      );
    }
    await repo.updateDebt(
      id,
      personName: 'Ali',
      totalKurus: 100000,
      paidKurus: 40000,
    );
  });

  test('a loan record cannot become a purchase or an income', () async {
    final card = await CardsRepo(db).add(
      name: 'Kart',
      bankName: 'Banka',
      theme: 0,
      limitKurus: 10000000,
      debtKurus: 0,
      statementDay: 25,
      dueDay: 5,
    );
    final id = await repo.addLoan(draft(day: 30, todayCounted: false));
    final moves = MovesRepo(db);
    final old = MoveRef((await rows()).single.id);
    for (final bad in [
      EntryDraft(
        kind: EntryKind.expense,
        amountKurus: 345000,
        date: DateTime(2026, 11, 30),
        categoryId: seedId('cat-exp-10'),
        payment: PaymentRef(PaymentKind.card, card),
        installments: 3,
      ),
      EntryDraft(
        kind: EntryKind.income,
        amountKurus: 345000,
        date: DateTime(2026, 11, 30),
        categoryId: seedId('cat-inc-0'),
        payment: cash,
      ),
    ]) {
      await expectLater(moves.replace(old, bad), throwsArgumentError);
    }
    expect((await live()).single.loanId, id);
    expect((await state(id)).paid, 9);
  });

  test('a record that is already gone cannot be replaced', () async {
    final debt = await repo.addDebt(personName: 'Ali', totalKurus: 100000);
    final moves = MovesRepo(db);
    DebtPaymentDraft pay(int amount) => DebtPaymentDraft(
      accountId: cashAccountId,
      debtId: debt,
      amountKurus: amount,
      date: DateTime(2026, 11, 30),
    );
    final a = await moves.add(pay(100));
    final edit = await moves.replace(a, pay(200));
    expect(edit.current, a);
    await moves.undoReplace(edit);
    // An in-place undo keeps the record, so editing it again works on the same ref.
    await moves.replace(a, pay(300));
    expect((await live()).map((m) => m.amountKurus), [300]);

    await moves.remove(a);
    await expectLater(moves.replace(a, pay(400)), throwsStateError);
    expect(await live(), isEmpty);
  });

  test('impossible loans are refused', () async {
    for (final bad in [
      draft(amount: 0),
      draft(total: 0, paid: 0),
      draft(total: 361),
      draft(day: 0),
      draft(day: 32),
      draft(paid: -1),
      draft(total: 8, paid: 8),
      draft(name: '  '),
    ]) {
      await expectLater(repo.addLoan(bad), throwsArgumentError);
    }
    expect(await db.select(db.loans).get(), isEmpty);

    final id = await repo.addLoan(draft(day: 30, todayCounted: false));
    await expectLater(repo.updateLoan(id, draft(paid: 0)), throwsArgumentError);
    await expectLater(
      repo.updateLoan(id, draft(paid: 25)),
      throwsArgumentError,
    );
    // Paid in full is allowed on an edit.
    await repo.updateLoan(id, draft(paid: 24));
    expect((await state(id)).closed, isTrue);
  });

  test('an archived payment writes nothing', () async {
    final accounts = AccountsRepo(db);
    final bank = await accounts.add(name: 'Banka', balanceKurus: 0);
    await repo.addLoan(draft(payment: PaymentRef(PaymentKind.account, bank)));
    await accounts.archive(bank);
    expect(await run(DateTime(2026, 12, 25, 9)), 0);
  });

  test('removing keeps the records and writes no more; undo', () async {
    final id = await repo.addLoan(draft(day: 30, todayCounted: false));
    await repo.removeLoan(id);
    expect(await repo.watchLoans().first, isEmpty);
    expect(await rules.watchRules().first, isEmpty);
    expect(await live(), hasLength(1));
    expect(await run(DateTime(2026, 11, 30, 23)), 0);
    await repo.undoRemoveLoan(id);
    expect(await repo.watchLoans().first, hasLength(1));
    expect(await run(DateTime(2026, 12, 30, 9)), 1);
  });

  test('undoing an add removes the loan and what it wrote', () async {
    final id = await repo.addLoan(draft(day: 30, todayCounted: false));
    await repo.undoAddLoan(id);
    expect(await repo.watchLoans().first, isEmpty);
    expect(await rules.watchRules().first, isEmpty);
    expect(await live(), isEmpty);
  });

  test('written dates of each loan include deleted records', () async {
    final id = await repo.addLoan(draft(day: 30, todayCounted: false));
    await MovesRepo(db).remove(MoveRef((await rows()).single.id));
    expect(await repo.watchWrittenDates().first, {
      id: [DateTime(2026, 11, 30)],
    });
    expect(await repo.watchMoves().first, isEmpty);
  });

  test('a card-paid installment raises the card debt', () async {
    final card = await CardsRepo(db).add(
      name: 'Kart',
      bankName: 'Banka',
      theme: 0,
      limitKurus: 10000000,
      debtKurus: 0,
      statementDay: 25,
      dueDay: 5,
    );
    await repo.addLoan(
      draft(
        day: 30,
        todayCounted: false,
        payment: PaymentRef(PaymentKind.card, card),
      ),
    );
    final row = (await db.select(db.cards).get()).single;
    expect(
      cardDebt(row, await rows(), const [], today: DateTime(2026, 11, 30)),
      345000,
    );
  });

  test(
    'a personal debt shrinks with payments that leave the account',
    () async {
      final id = await repo.addDebt(
        personName: ' Ali ',
        totalKurus: 300000,
        paidKurus: 100000,
      );
      Future<PersonalDebt> debt() => (db.select(
        db.personalDebts,
      )..where((d) => d.id.equals(id))).getSingle();
      expect((await debt()).personName, 'Ali');

      final moves = MovesRepo(db);
      final ref = await moves.add(
        DebtPaymentDraft(
          accountId: cashAccountId,
          debtId: id,
          amountKurus: 50000,
          date: DateTime(2026, 11, 30),
        ),
      );
      expect(debtLeft(await debt(), await rows()), 150000);
      final account = (await db.select(db.accounts).get()).single;
      expect(
        accountBalance(account, await rows(), today: now),
        account.openingBalanceKurus - 50000,
      );
      expect(await repo.watchMoves().first, hasLength(1));
      await moves.remove(ref);
      expect(debtLeft(await debt(), await rows()), 200000);
    },
  );

  test('a debt can be edited, removed and restored', () async {
    final id = await repo.addDebt(personName: 'Ali', totalKurus: 100);
    final before = (await repo.watchDebts().first).single;
    await repo.updateDebt(
      id,
      personName: 'Veli',
      totalKurus: 200,
      paidKurus: 50,
    );
    var row = (await repo.watchDebts().first).single;
    expect(
      (row.personName, row.totalKurus, row.paidAtStartKurus),
      ('Veli', 200, 50),
    );
    await repo.restoreDebt(before);
    row = (await repo.watchDebts().first).single;
    expect(row.personName, 'Ali');
    await repo.removeDebt(id);
    expect(await repo.watchDebts().first, isEmpty);
    await repo.restoreDebt(before);
    expect(await repo.watchDebts().first, hasLength(1));
  });

  test('impossible debts are refused', () async {
    for (final (name, total, paid) in [
      ('', 100, 0),
      ('Ali', 0, 0),
      ('Ali', 100, -1),
      ('Ali', 100, 101),
    ]) {
      await expectLater(
        repo.addDebt(personName: name, totalKurus: total, paidKurus: paid),
        throwsArgumentError,
      );
    }
  });
}
