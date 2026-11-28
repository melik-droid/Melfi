import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/database/app_database.dart';
import 'package:melfi/features/expense/expense_actions.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Future<Account> accountById(String id) {
    return (db.select(db.accounts)..where((t) => t.id.equals(id))).getSingle();
  }

  Future<String> createTestCard() {
    return db.createCreditCard(
      name: 'İş Bankası',
      bankName: 'İş Bankası',
      creditLimitKurus: 31210000,
      currentDebtKurus: 0,
      closingDay: 10,
      dueDay: 20,
      minPaymentRate: 0.40,
      contractualMonthlyRate: 0.045,
      overdueMonthlyRate: 0.048,
    );
  }

  group('expense_actions', () {
    test('cash expense saves and undoes', () async {
      final before = await accountById('acc_cash_try');

      final saved = await saveExpense(
        db,
        ExpenseDraft(
          amountKurus: 45000,
          date: DateTime(2026, 11, 27),
          accountId: 'acc_cash_try',
          categoryId: 'cat_exp_market',
          categoryName: 'Market & Gıda',
        ),
        isCreditCard: false,
      );

      expect(saved, isA<SavedTransaction>());

      final afterSave = await accountById('acc_cash_try');
      expect(afterSave.balanceKurus, before.balanceKurus - 45000);

      final recentAfterSave = await db.watchRecentTransactions().first;
      expect(recentAfterSave, hasLength(1));
      expect(recentAfterSave.single.description, 'Market & Gıda');
      expect(recentAfterSave.single.type, 'expense');
      expect(recentAfterSave.single.amountKurus, 45000);

      await undoExpense(db, saved);

      final afterUndo = await accountById('acc_cash_try');
      expect(afterUndo.balanceKurus, before.balanceKurus);
      expect(await db.watchRecentTransactions().first, isEmpty);
    });

    test('card installment saves and undoes', () async {
      final cardId = await createTestCard();

      final saved = await saveExpense(
        db,
        ExpenseDraft(
          amountKurus: 100000,
          date: DateTime(2026, 11, 12),
          accountId: cardId,
          categoryId: 'cat_exp_shopping',
          categoryName: 'Alışveriş & Teknoloji',
          installments: 3,
        ),
        isCreditCard: true,
      );

      expect(saved, isA<SavedInstallment>());
      final planId = (saved as SavedInstallment).planId;

      final upcomingBeforeUndo = await db
          .watchUpcomingInstallments(accountId: cardId)
          .first;
      expect(upcomingBeforeUndo, hasLength(3));

      final cardAfterSave = await accountById(cardId);
      expect(cardAfterSave.balanceKurus, -100000);

      await undoExpense(db, saved);

      final plan = await (db.select(
        db.installmentPlans,
      )..where((t) => t.id.equals(planId))).getSingle();
      expect(plan.deletedAt, isNotNull);

      final items = await (db.select(
        db.installmentItems,
      )..where((t) => t.planId.equals(planId))).get();
      expect(items, hasLength(3));
      for (final item in items) {
        expect(item.deletedAt, isNotNull);
      }

      final txs = await (db.select(
        db.transactions,
      )..where((t) => t.installmentPlanId.equals(planId))).get();
      expect(txs, hasLength(1));
      expect(txs.single.deletedAt, isNotNull);

      final cardAfterUndo = await accountById(cardId);
      expect(cardAfterUndo.balanceKurus, 0);

      final upcomingAfterUndo = await db
          .watchUpcomingInstallments(accountId: cardId)
          .first;
      expect(upcomingAfterUndo, isEmpty);
      expect(await db.watchRecentTransactions().first, isEmpty);

      final deleteSyncs = await (db.select(
        db.syncOutbox,
      )..where((t) => t.operation.equals('delete'))).get();
      expect(
        deleteSyncs.where(
          (s) => s.tableNameCol == 'installment_plans' && s.recordId == planId,
        ),
        hasLength(1),
      );
      expect(
        deleteSyncs.where((s) => s.tableNameCol == 'installment_items'),
        hasLength(3),
      );
      expect(
        deleteSyncs.where(
          (s) =>
              s.tableNameCol == 'transactions' && s.recordId == txs.single.id,
        ),
        hasLength(1),
      );
    });

    test('card single purchase is a plain transaction', () async {
      final cardId = await createTestCard();

      final saved = await saveExpense(
        db,
        ExpenseDraft(
          amountKurus: 25000,
          date: DateTime(2026, 11, 27),
          accountId: cardId,
          installments: 1,
        ),
        isCreditCard: true,
      );

      expect(saved, isA<SavedTransaction>());

      final recent = await db.watchRecentTransactions().first;
      expect(recent, hasLength(1));
      expect(recent.single.description, 'Harcama');
      expect(recent.single.installmentPlanId, isNull);
      expect(
        await db.watchUpcomingInstallments(accountId: cardId).first,
        isEmpty,
      );

      final cardAfterSave = await accountById(cardId);
      expect(cardAfterSave.balanceKurus, -25000);

      await undoExpense(db, saved);
      expect((await accountById(cardId)).balanceKurus, 0);
    });

    test('non-card account ignores installments greater than 1', () async {
      final saved = await saveExpense(
        db,
        ExpenseDraft(
          amountKurus: 60000,
          date: DateTime(2026, 11, 27),
          accountId: 'acc_cash_try',
          installments: 3,
        ),
        isCreditCard: false,
      );

      expect(saved, isA<SavedTransaction>());
    });

    test('delete and restore plain', () async {
      final initialBalance = (await accountById('acc_cash_try')).balanceKurus;

      final saved = await saveExpense(
        db,
        ExpenseDraft(
          amountKurus: 45000,
          date: DateTime(2026, 11, 27),
          accountId: 'acc_cash_try',
          categoryId: 'cat_exp_market',
          categoryName: 'Market & Gıda',
        ),
        isCreditCard: false,
      );

      final txBeforeDelete = (await db.watchRecentTransactions().first).single;
      expect(savedExpenseOf(txBeforeDelete), isA<SavedTransaction>());
      final balanceAfterSave = (await accountById('acc_cash_try')).balanceKurus;
      expect(balanceAfterSave, initialBalance - 45000);

      await deleteExpense(db, saved);
      expect(
        (await accountById('acc_cash_try')).balanceKurus,
        initialBalance,
      );
      expect(await db.watchRecentTransactions().first, isEmpty);

      await restoreExpense(db, saved);
      expect(
        (await accountById('acc_cash_try')).balanceKurus,
        balanceAfterSave,
      );

      final restoredTxs = await db.watchRecentTransactions().first;
      expect(restoredTxs, hasLength(1));
      expect(restoredTxs.single.id, txBeforeDelete.id);
      expect(restoredTxs.single.deletedAt, isNull);

      // Restoring an already active transaction is a no-op.
      await restoreExpense(db, saved);
      expect(
        (await accountById('acc_cash_try')).balanceKurus,
        balanceAfterSave,
      );

      final upsertSyncs = await (db.select(db.syncOutbox)
            ..where(
              (t) =>
                  t.tableNameCol.equals('transactions') &
                  t.recordId.equals(txBeforeDelete.id) &
                  t.operation.equals('upsert'),
            ))
          .get();
      // One from initial insert, one from restore.
      expect(upsertSyncs, hasLength(2));
    });

    test('delete and restore installment', () async {
      final cardId = await createTestCard();

      final saved = await saveExpense(
        db,
        ExpenseDraft(
          amountKurus: 120000,
          date: DateTime(2026, 11, 12),
          accountId: cardId,
          categoryId: 'cat_exp_shopping',
          categoryName: 'Alışveriş & Teknoloji',
          installments: 3,
        ),
        isCreditCard: true,
      );

      expect(saved, isA<SavedInstallment>());
      final planId = (saved as SavedInstallment).planId;
      final balanceBeforeDelete = (await accountById(cardId)).balanceKurus;
      expect(balanceBeforeDelete, -120000);

      final txBeforeDelete = (await db.watchRecentTransactions().first).single;
      final derived = savedExpenseOf(txBeforeDelete);
      expect(derived, isA<SavedInstallment>());
      expect((derived as SavedInstallment).planId, planId);

      await deleteExpense(db, derived);
      expect((await accountById(cardId)).balanceKurus, 0);
      expect(
        await db.watchUpcomingInstallments(accountId: cardId).first,
        isEmpty,
      );
      expect(await db.watchRecentTransactions().first, isEmpty);

      await restoreExpense(db, derived);

      final plan = await (db.select(
        db.installmentPlans,
      )..where((t) => t.id.equals(planId))).getSingle();
      expect(plan.deletedAt, isNull);

      final items = await (db.select(
        db.installmentItems,
      )..where((t) => t.planId.equals(planId))).get();
      expect(items, hasLength(3));
      for (final item in items) {
        expect(item.deletedAt, isNull);
      }

      final upcomingAfterRestore = await db
          .watchUpcomingInstallments(accountId: cardId)
          .first;
      expect(upcomingAfterRestore, hasLength(3));

      final txsAfterRestore = await db.watchRecentTransactions().first;
      expect(txsAfterRestore, hasLength(1));
      expect(txsAfterRestore.single.deletedAt, isNull);
      expect(txsAfterRestore.single.installmentPlanId, planId);

      expect((await accountById(cardId)).balanceKurus, balanceBeforeDelete);

      // Restoring an already active installment plan does not double-apply balance.
      await restoreExpense(db, derived);
      expect((await accountById(cardId)).balanceKurus, balanceBeforeDelete);
    });

    test('replace 3 taksit with 6', () async {
      final cardId = await createTestCard();

      final oldSaved = await saveExpense(
        db,
        ExpenseDraft(
          amountKurus: 180000,
          date: DateTime(2026, 11, 12),
          accountId: cardId,
          categoryId: 'cat_exp_shopping',
          categoryName: 'Alışveriş & Teknoloji',
          installments: 3,
        ),
        isCreditCard: true,
      );
      final oldPlanId = (oldSaved as SavedInstallment).planId;
      final balanceAfterOriginal = (await accountById(cardId)).balanceKurus;
      expect(balanceAfterOriginal, -180000);

      final oldTx = (await db.watchRecentTransactions().first).single;
      final oldPlanRow = await (db.select(
        db.installmentPlans,
      )..where((t) => t.id.equals(oldPlanId))).getSingle();
      final oldDraft = draftOf(oldTx, plan: oldPlanRow);
      expect(oldDraft.amountKurus, 180000);
      expect(oldDraft.installments, 3);

      final newSaved = await replaceExpense(
        db,
        oldSaved,
        ExpenseDraft(
          amountKurus: 180000,
          date: DateTime(2026, 11, 12),
          accountId: cardId,
          categoryId: 'cat_exp_shopping',
          categoryName: 'Alışveriş & Teknoloji',
          installments: 6,
        ),
        isCreditCard: true,
      );
      expect(newSaved, isA<SavedInstallment>());
      final newPlanId = (newSaved as SavedInstallment).planId;
      expect(newPlanId, isNot(oldPlanId));

      final activePlans = await (db.select(
        db.installmentPlans,
      )..where((t) => t.deletedAt.isNull())).get();
      expect(activePlans, hasLength(1));
      expect(activePlans.single.id, newPlanId);
      expect(activePlans.single.installmentCount, 6);

      final activeItems = await (db.select(
        db.installmentItems,
      )..where((t) => t.deletedAt.isNull())).get();
      expect(activeItems, hasLength(6));
      for (final item in activeItems) {
        expect(item.planId, newPlanId);
      }

      final deletedOldPlan = await (db.select(
        db.installmentPlans,
      )..where((t) => t.id.equals(oldPlanId))).getSingle();
      expect(deletedOldPlan.deletedAt, isNotNull);

      expect((await accountById(cardId)).balanceKurus, balanceAfterOriginal);

      // Replacing with a different amount changes card balance only by difference.
      await replaceExpense(
        db,
        newSaved,
        ExpenseDraft(
          amountKurus: 240000,
          date: DateTime(2026, 11, 12),
          accountId: cardId,
          categoryId: 'cat_exp_shopping',
          categoryName: 'Alışveriş & Teknoloji',
          installments: 6,
        ),
        isCreditCard: true,
      );
      expect((await accountById(cardId)).balanceKurus, -240000);
    });

    test(
      'draftOf preserves original description even when category changes',
      () async {
        await db.recordTransaction(
          accountId: 'acc_cash_try',
          type: 'expense',
          amountKurus: 32500,
          occurredAt: DateTime(2026, 11, 27),
          description: 'MIGROS SANAL',
          categoryId: 'cat_exp_other',
        );

        final originalTx = (await db.watchRecentTransactions().first).single;
        final draft = draftOf(originalTx);
        expect(draft.description, 'MIGROS SANAL');

        await replaceExpense(
          db,
          savedExpenseOf(originalTx),
          ExpenseDraft(
            amountKurus: draft.amountKurus,
            date: draft.date,
            accountId: draft.accountId,
            categoryId: 'cat_exp_market',
            categoryName: 'Market & Gıda',
            description: draft.description,
            installments: draft.installments,
          ),
          isCreditCard: false,
        );

        final updatedTxs = await db.watchRecentTransactions().first;
        expect(updatedTxs, hasLength(1));
        expect(updatedTxs.single.description, 'MIGROS SANAL');
        expect(updatedTxs.single.categoryId, 'cat_exp_market');
      },
    );
  });
}
