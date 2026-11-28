import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:melfi/core/database/app_database.dart';
import 'package:melfi/core/database/database_provider.dart';
import 'package:melfi/features/debt/debt_providers.dart';

final emptyDbOverrides = [
  databaseProvider.overrideWith((ref) {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    ref.onDispose(db.close);
    return db;
  }),
  accountsStreamProvider.overrideWith((ref) => Stream.value(const <Account>[])),
  categoriesStreamProvider.overrideWith(
    (ref) => Stream.value(const <Category>[]),
  ),
  recentTransactionsStreamProvider.overrideWith(
    (ref) => Stream.value(const <Transaction>[]),
  ),
  monthTransactionsProvider.overrideWith(
    (ref, month) => Stream.value(const <Transaction>[]),
  ),
  monthBudgetsProvider.overrideWith(
    (ref, yearMonth) => Stream.value(const <Budget>[]),
  ),
  creditCardsStreamProvider.overrideWith(
    (ref) => Stream.value(const <(Account, CreditCardProfile)>[]),
  ),
  upcomingInstallmentsStreamProvider.overrideWith(
    (ref) => Stream.value(const <InstallmentItem>[]),
  ),
  activeLoansStreamProvider.overrideWith((ref) => Stream.value(const <Loan>[])),
  kmhAccountsStreamProvider.overrideWith(
    (ref) => Stream.value(const <(Account, KmhProfile)>[]),
  ),
  personalDebtsStreamProvider.overrideWith(
    (ref) => Stream.value(const <PersonalDebt>[]),
  ),
  recurringRulesStreamProvider.overrideWith(
    (ref) => Stream.value(const <RecurringRule>[]),
  ),
  savingsGoalsStreamProvider.overrideWith(
    (ref) => Stream.value(const <SavingsGoal>[]),
  ),
  monthSavingsMovesProvider.overrideWith(
    (ref, month) => Stream.value(const <SavingsMove>[]),
  ),
  assetHoldingsStreamProvider.overrideWith(
    (ref) => Stream.value(const <AssetHolding>[]),
  ),
  pendingSyncCountProvider.overrideWith((ref) => Stream.value(0)),
  reviewCountProvider.overrideWith((ref) => Stream.value(0)),
  merchantRulesProvider.overrideWith(
    (ref) => Stream.value(const <MerchantRule>[]),
  ),
  settingProvider.overrideWith((ref, key) => Stream.value(null)),
  debtSettingsProvider.overrideWith(
    (ref) => Stream.value(const DebtSettings()),
  ),
];
