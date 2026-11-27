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
  });
}
