import '../../core/database/app_database.dart';

class ExpenseDraft {
  const ExpenseDraft({
    required this.amountKurus,
    required this.date,
    required this.accountId,
    this.categoryId,
    this.categoryName,
    this.description,
    this.installments = 1,
  });

  final int amountKurus;
  final DateTime date;
  final String accountId;
  final String? categoryId;
  final String? categoryName;
  final String? description;
  final int installments;
}

sealed class SavedExpense {
  const SavedExpense();
}

final class SavedTransaction extends SavedExpense {
  const SavedTransaction(this.id);

  final String id;
}

final class SavedInstallment extends SavedExpense {
  const SavedInstallment(this.planId);

  final String planId;
}

Future<SavedExpense> saveExpense(
  AppDatabase db,
  ExpenseDraft d, {
  required bool isCreditCard,
}) async {
  final description = d.description ?? d.categoryName ?? 'Harcama';
  if (isCreditCard && d.installments > 1) {
    final planId = await db.createInstallmentPurchase(
      cardAccountId: d.accountId,
      description: description,
      totalAmountKurus: d.amountKurus,
      installmentCount: d.installments,
      purchaseDate: d.date,
      categoryId: d.categoryId,
    );
    return SavedInstallment(planId);
  }

  final id = await db.recordTransaction(
    accountId: d.accountId,
    type: 'expense',
    amountKurus: d.amountKurus,
    occurredAt: d.date,
    description: description,
    categoryId: d.categoryId,
  );
  return SavedTransaction(id);
}

Future<void> undoExpense(AppDatabase db, SavedExpense saved) {
  return switch (saved) {
    SavedTransaction(:final id) => db.softDeleteTransaction(id),
    SavedInstallment(:final planId) => db.deleteInstallmentPurchase(planId),
  };
}

SavedExpense savedExpenseOf(Transaction tx) {
  final planId = tx.installmentPlanId;
  if (planId != null) {
    return SavedInstallment(planId);
  }
  return SavedTransaction(tx.id);
}

Future<void> deleteExpense(AppDatabase db, SavedExpense e) {
  return undoExpense(db, e);
}

Future<void> restoreExpense(AppDatabase db, SavedExpense e) {
  return switch (e) {
    SavedTransaction(:final id) => db.restoreTransaction(id),
    SavedInstallment(:final planId) => db.restoreInstallmentPurchase(planId),
  };
}

Future<SavedExpense> replaceExpense(
  AppDatabase db,
  SavedExpense old,
  ExpenseDraft d, {
  required bool isCreditCard,
}) {
  return db.transaction(() async {
    await deleteExpense(db, old);
    return saveExpense(db, d, isCreditCard: isCreditCard);
  });
}

ExpenseDraft draftOf(Transaction tx, {InstallmentPlan? plan}) {
  final rawDesc = plan?.description ?? tx.description;
  final desc = rawDesc.isNotEmpty ? rawDesc : null;
  return ExpenseDraft(
    amountKurus: plan?.totalAmountKurus ?? tx.amountKurus,
    date: plan?.purchaseDate ?? tx.occurredAt,
    accountId: plan?.accountId ?? tx.accountId,
    categoryId: plan?.categoryId ?? tx.categoryId,
    description: desc,
    installments: plan?.installmentCount ?? 1,
  );
}
