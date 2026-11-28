import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_database.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final accountsStreamProvider = StreamProvider<List<Account>>((ref) {
  return ref.watch(databaseProvider).watchActiveAccounts();
});

final categoriesStreamProvider = StreamProvider<List<Category>>((ref) {
  return ref.watch(databaseProvider).watchCategories();
});

final recentTransactionsStreamProvider = StreamProvider<List<Transaction>>((
  ref,
) {
  return ref.watch(databaseProvider).watchRecentTransactions(limit: 150);
});

final monthTransactionsProvider =
    StreamProvider.family<List<Transaction>, DateTime>((ref, month) {
      return ref
          .watch(databaseProvider)
          .watchTransactionsForMonth(month.year, month.month);
    });

final monthBudgetsProvider = StreamProvider.family<List<Budget>, String>((
  ref,
  yearMonth,
) {
  return ref.watch(databaseProvider).watchEffectiveBudgets(yearMonth);
});

final reviewCountProvider = StreamProvider<int>((ref) {
  return ref.watch(databaseProvider).watchReviewCount();
});

final merchantRulesProvider = StreamProvider<List<MerchantRule>>((ref) {
  return ref.watch(databaseProvider).watchMerchantRules();
});

final creditCardsStreamProvider =
    StreamProvider<List<(Account, CreditCardProfile)>>((ref) {
      return ref.watch(databaseProvider).watchCreditCards();
    });

final upcomingInstallmentsStreamProvider =
    StreamProvider<List<InstallmentItem>>((ref) {
      return ref.watch(databaseProvider).watchUpcomingInstallments();
    });

final activeLoansStreamProvider = StreamProvider<List<Loan>>((ref) {
  return ref.watch(databaseProvider).watchActiveLoans();
});

final kmhAccountsStreamProvider = StreamProvider<List<(Account, KmhProfile)>>((
  ref,
) {
  return ref.watch(databaseProvider).watchKmhAccounts();
});

final personalDebtsStreamProvider = StreamProvider<List<PersonalDebt>>((ref) {
  return ref.watch(databaseProvider).watchPersonalDebts();
});

final recurringRulesStreamProvider = StreamProvider<List<RecurringRule>>((ref) {
  return ref.watch(databaseProvider).watchRecurringRules();
});

final savingsGoalsStreamProvider = StreamProvider<List<SavingsGoal>>((ref) {
  return ref.watch(databaseProvider).watchSavingsGoals();
});

final monthSavingsMovesProvider =
    StreamProvider.family<List<SavingsMove>, DateTime>((ref, month) {
      return ref.watch(databaseProvider).watchSavingsMovesForMonth(month);
    });

final assetHoldingsStreamProvider = StreamProvider<List<AssetHolding>>((ref) {
  return ref.watch(databaseProvider).watchAssetHoldings();
});

final pendingSyncCountProvider = StreamProvider<int>((ref) {
  return ref.watch(databaseProvider).watchPendingSyncCount();
});

final settingProvider = StreamProvider.family<String?, String>((ref, key) {
  return ref.watch(databaseProvider).watchSetting(key);
});
