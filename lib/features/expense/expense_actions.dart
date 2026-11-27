import '../../core/database/app_database.dart';

class ExpenseDraft {
  const ExpenseDraft({
    required this.amountKurus,
    required this.date,
    required this.accountId,
    this.categoryId,
    this.categoryName,
    this.installments = 1,
  });

  final int amountKurus;
  final DateTime date;
  final String accountId;
  final String? categoryId;
  final String? categoryName;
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
  final description = d.categoryName ?? 'Harcama';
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
