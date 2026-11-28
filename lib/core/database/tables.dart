import 'package:drift/drift.dart';

class Accounts extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// checking | cash | credit_card | kmh | savings
  TextColumn get type => text()();
  TextColumn get bankName => text().nullable()();
  TextColumn get currency => text().withDefault(const Constant('TRY'))();
  IntColumn get balanceKurus => integer().withDefault(const Constant(0))();
  IntColumn get colorHex => integer().withDefault(const Constant(0xFF0F766E))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class CreditCardProfiles extends Table {
  TextColumn get accountId => text().references(Accounts, #id)();
  IntColumn get creditLimitKurus => integer()();
  IntColumn get closingDay => integer()();
  IntColumn get dueDay => integer()();
  RealColumn get minPaymentRate => real().withDefault(const Constant(0.40))();
  RealColumn get contractualMonthlyRate =>
      real().withDefault(const Constant(0.045))();
  RealColumn get overdueMonthlyRate =>
      real().withDefault(const Constant(0.048))();
  RealColumn get kkdfRate => real().withDefault(const Constant(0.15))();
  RealColumn get bsmvRate => real().withDefault(const Constant(0.15))();
  TextColumn get last4 => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {accountId};
}

class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// income | expense
  TextColumn get kind => text()();
  IntColumn get iconCodePoint => integer()();
  IntColumn get colorHex => integer()();
  BoolColumn get isSystem => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Transactions extends Table {
  TextColumn get id => text()();
  TextColumn get accountId => text().references(Accounts, #id)();
  TextColumn get counterpartyAccountId => text().nullable()();
  TextColumn get categoryId => text().nullable()();

  /// income | expense | transfer | card_payment | interest
  TextColumn get type => text()();

  /// Her zaman pozitif büyüklük; yönü `type` belirler.
  IntColumn get amountKurus => integer()();
  DateTimeColumn get occurredAt => dateTime()();
  TextColumn get description => text()();
  TextColumn get note => text().nullable()();
  BoolColumn get isFixed => boolean().withDefault(const Constant(false))();
  TextColumn get installmentPlanId => text().nullable()();
  IntColumn get installmentNumber => integer().nullable()();
  TextColumn get importHash => text().nullable()();
  BoolColumn get needsReview => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class InstallmentPlans extends Table {
  TextColumn get id => text()();
  TextColumn get accountId => text().references(Accounts, #id)();
  TextColumn get categoryId => text().nullable()();
  TextColumn get description => text()();
  IntColumn get totalAmountKurus => integer()();
  IntColumn get installmentCount => integer()();
  DateTimeColumn get purchaseDate => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class InstallmentItems extends Table {
  TextColumn get id => text()();
  TextColumn get planId => text().references(InstallmentPlans, #id)();
  TextColumn get accountId => text().references(Accounts, #id)();
  IntColumn get installmentNumber => integer()();
  IntColumn get totalInstallments => integer()();
  IntColumn get amountKurus => integer()();
  DateTimeColumn get statementMonth => dateTime()();
  BoolColumn get isPaid => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Loans extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get bankName => text().nullable()();

  /// consumer | auto | mortgage
  TextColumn get loanType => text().withDefault(const Constant('consumer'))();
  IntColumn get principalKurus => integer()();
  IntColumn get remainingPrincipalKurus => integer()();
  RealColumn get monthlyInterestRate => real()();
  RealColumn get kkdfRate => real().withDefault(const Constant(0.15))();
  RealColumn get bsmvRate => real().withDefault(const Constant(0.15))();
  IntColumn get termMonths => integer()();
  IntColumn get paidInstallments => integer().withDefault(const Constant(0))();
  IntColumn get monthlyInstallmentKurus => integer()();
  DateTimeColumn get firstDueDate => dateTime()();
  TextColumn get linkedAccountId => text().nullable()();
  BoolColumn get isClosed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class KmhProfiles extends Table {
  TextColumn get accountId => text().references(Accounts, #id)();
  IntColumn get limitKurus => integer()();
  RealColumn get monthlyInterestRate =>
      real().withDefault(const Constant(0.05))();
  RealColumn get kkdfRate => real().withDefault(const Constant(0.15))();
  RealColumn get bsmvRate => real().withDefault(const Constant(0.15))();
  IntColumn get statementDay => integer().withDefault(const Constant(1))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {accountId};
}

class KmhEntries extends Table {
  TextColumn get id => text()();
  TextColumn get accountId => text().references(Accounts, #id)();
  DateTimeColumn get entryDate => dateTime()();

  /// Negatif bakiye KMH kullanımını gösterir (örn. -1500000 = -15.000 TL).
  IntColumn get balanceAfterKurus => integer()();
  IntColumn get deltaKurus => integer()();
  TextColumn get note => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class PersonalDebts extends Table {
  TextColumn get id => text()();
  TextColumn get personName => text()();

  /// i_owe | owed_to_me
  TextColumn get direction => text().withDefault(const Constant('i_owe'))();
  IntColumn get totalAmountKurus => integer()();
  IntColumn get paidAmountKurus => integer().withDefault(const Constant(0))();
  DateTimeColumn get dueDate => dateTime().nullable()();
  TextColumn get note => text().nullable()();
  BoolColumn get isSettled => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class PersonalDebtPayments extends Table {
  TextColumn get id => text()();
  TextColumn get debtId => text().references(PersonalDebts, #id)();
  IntColumn get amountKurus => integer()();
  DateTimeColumn get paidAt => dateTime()();
  TextColumn get accountId => text().nullable()();
  TextColumn get note => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Budgets extends Table {
  TextColumn get id => text()();
  TextColumn get categoryId => text().references(Categories, #id)();

  /// YYYY-MM formatında (örn. 2026-11)
  TextColumn get yearMonth => text()();
  IntColumn get limitKurus => integer()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class RecurringRules extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();

  /// income | expense
  TextColumn get type => text()();

  /// income | bill | subscription
  TextColumn get kind => text().withDefault(const Constant('bill'))();
  TextColumn get accountId => text().references(Accounts, #id)();
  TextColumn get categoryId => text().nullable()();
  IntColumn get amountKurus => integer()();
  IntColumn get dayOfMonth => integer()();
  BoolColumn get isFixed => boolean().withDefault(const Constant(true))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get cancelledAt => dateTime().nullable()();
  TextColumn get lastExecutedMonth => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SavingsGoals extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get targetAmountKurus => integer()();
  IntColumn get currentAmountKurus =>
      integer().withDefault(const Constant(0))();
  DateTimeColumn get targetDate => dateTime().nullable()();
  IntColumn get monthlyContributionKurus =>
      integer().withDefault(const Constant(0))();
  IntColumn get colorHex => integer().withDefault(const Constant(0xFF059669))();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class AssetHoldings extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// deposit | fx | gold | fund
  TextColumn get assetType => text()();
  TextColumn get currency => text().withDefault(const Constant('TRY'))();
  RealColumn get quantity => real().withDefault(const Constant(1.0))();

  /// 1 birim varlığın güncel TL kuruş karşılığı.
  IntColumn get unitPriceTryKurus => integer()();

  /// Mevduat için yıllık brüt faiz oranı (örn. 0.45 = %45).
  RealColumn get annualGrossRate => real().nullable()();
  RealColumn get withholdingTaxRate => real().nullable()();
  DateTimeColumn get maturityDate => dateTime().nullable()();
  TextColumn get goalId => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SyncOutbox extends Table {
  TextColumn get id => text()();
  TextColumn get tableNameCol => text()();
  TextColumn get recordId => text()();

  /// upsert | delete
  TextColumn get operation => text()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get createdAt => dateTime()();
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

class MerchantRules extends Table {
  TextColumn get id => text()();
  TextColumn get pattern => text()();
  TextColumn get categoryId => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SavingsMoves extends Table {
  TextColumn get id => text()();
  TextColumn get goalId => text().references(SavingsGoals, #id)();
  IntColumn get amountKurus => integer()();
  DateTimeColumn get at => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class PurchaseQueue extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get amountKurus => integer()();
  DateTimeColumn get addedAt => dateTime()();
  DateTimeColumn get postponedUntil => dateTime().nullable()();

  /// bought | dropped
  TextColumn get decision => text().nullable()();
  DateTimeColumn get decidedAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
