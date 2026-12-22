import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:uuid/uuid.dart';

import 'converters.dart';

const _uuid = Uuid();

/// Where new ids come from. A test that has to play out the same each time sets
/// its own.
@visibleForTesting
String Function() makeId = _uuid.v4;

/// A new record id. Public because the generated code calls it.
String newId() => makeId();

/// Columns every synced record has. Rows are soft deleted.
mixin SyncColumns on Table {
  TextColumn get id => text().clientDefault(newId)();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('Account')
@TableIndex.sql(
  "CREATE UNIQUE INDEX one_cash ON accounts (kind) "
  "WHERE kind = 'cash' AND deleted_at IS NULL",
)
class Accounts extends Table with SyncColumns {
  TextColumn get name => text()();

  /// bank | cash
  TextColumn get kind => text()();
  TextColumn get bankName => text().nullable()();

  /// The balance at [openingAt]; older records do not change it.
  IntColumn get openingBalanceKurus => integer()();
  DateTimeColumn get openingAt => dateTime()();
  IntColumn get overdraftLimitKurus => integer().nullable()();
  DateTimeColumn get archivedAt => dateTime().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  List<String> get customConstraints => [
    "CHECK (kind IN ('bank', 'cash'))",
    "CHECK (kind <> 'cash' OR archived_at IS NULL)",
  ];
}

@DataClassName('CardRow')
class Cards extends Table with SyncColumns {
  TextColumn get name => text()();
  TextColumn get bankName => text()();
  TextColumn get last4 => text().nullable()();

  /// Card face colour, an index into the app's colour list.
  IntColumn get theme => integer()();

  /// Card face pattern, an index into the app's pattern list; null means the
  /// one the card's id picks (schema 1 cards).
  IntColumn get pattern => integer().nullable()();
  IntColumn get limitKurus => integer()();

  /// The debt at [openingAt]; older records do not change it.
  IntColumn get openingDebtKurus => integer()();
  DateTimeColumn get openingAt => dateTime()();
  IntColumn get statementDay => integer()();
  IntColumn get dueDay => integer()();
  DateTimeColumn get archivedAt => dateTime().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  List<String> get customConstraints => [
    'CHECK (theme BETWEEN 0 AND 63)',
    'CHECK (pattern IS NULL OR pattern BETWEEN 0 AND 63)',
    'CHECK (limit_kurus > 0)',
    "CHECK (last4 IS NULL OR "
        "(length(last4) = 4 AND last4 NOT GLOB '*[^0-9]*'))",
    'CHECK (statement_day BETWEEN 1 AND 31)',
    'CHECK (due_day BETWEEN 1 AND 31)',
  ];
}

@DataClassName('Category')
@TableIndex.sql(
  'CREATE UNIQUE INDEX category_name ON categories (kind, name_key) '
  'WHERE deleted_at IS NULL',
)
class Categories extends Table with SyncColumns {
  TextColumn get name => text()();

  /// [name] lowercased the Turkish way, for uniqueness.
  TextColumn get nameKey => text()();

  /// expense | income
  TextColumn get kind => text()();

  /// A Lucide icon name.
  TextColumn get icon => text()();
  IntColumn get color => integer().nullable()();
  TextColumn get keywords => text()
      .map(const StringListConverter())
      .withDefault(const Constant('[]'))();
  IntColumn get monthlyLimitKurus => integer().nullable()();

  /// "Diğer": cannot be deleted or renamed.
  BoolColumn get isFallback => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  List<String> get customConstraints => [
    "CHECK (kind IN ('expense', 'income'))",
  ];
}

@DataClassName('Movement')
@TableIndex.sql(
  'CREATE UNIQUE INDEX movement_rule_date ON movements (rule_id, rule_date) '
  'WHERE rule_id IS NOT NULL',
)
@TableIndex.sql('CREATE INDEX movement_date ON movements (date)')
class Movements extends Table with SyncColumns {
  /// income | expense | card_payment | debt_payment | transfer
  TextColumn get kind => text()();

  /// Always positive; [kind] gives the direction.
  IntColumn get amountKurus => integer()();
  TextColumn get date => text().map(const DateOnlyConverter())();
  TextColumn get note => text().nullable()();
  TextColumn get categoryId => text().nullable().references(Categories, #id)();

  /// Where the money leaves from, or arrives for income.
  @ReferenceName('movements')
  TextColumn get accountId => text().nullable().references(Accounts, #id)();
  TextColumn get cardId => text().nullable().references(Cards, #id)();
  @ReferenceName('incomingTransfers')
  TextColumn get toAccountId => text().nullable().references(Accounts, #id)();
  TextColumn get personalDebtId =>
      text().nullable().references(PersonalDebts, #id)();

  /// Set on each installment of a purchase.
  TextColumn get purchaseId =>
      text().nullable().references(InstallmentPurchases, #id)();
  IntColumn get installmentNo => integer().nullable()();

  /// Set on movements written by a recurring rule.
  TextColumn get ruleId => text().nullable().references(RecurringRules, #id)();
  TextColumn get ruleDate => text().nullable().map(const DateOnlyConverter())();
  TextColumn get loanId => text().nullable().references(Loans, #id)();

  /// posted | pending | skipped
  TextColumn get status => text().withDefault(const Constant('posted'))();

  /// True while the record is as a rule wrote it and nobody has touched it.
  BoolColumn get generated => boolean().withDefault(const Constant(false))();

  @override
  List<String> get customConstraints => [
    'CHECK (amount_kurus > 0)',
    "CHECK (status IN ('posted', 'pending', 'skipped'))",
    'CHECK ((purchase_id IS NULL) = (installment_no IS NULL))',
    "CHECK (purchase_id IS NULL OR (kind = 'expense' AND card_id IS NOT NULL))",
    'CHECK (installment_no IS NULL OR installment_no BETWEEN 1 AND 36)',
    'CHECK ((rule_id IS NULL) = (rule_date IS NULL))',
    "CHECK ("
        "(kind = 'expense' AND (account_id IS NULL) <> (card_id IS NULL) "
        'AND to_account_id IS NULL AND personal_debt_id IS NULL) OR '
        "(kind = 'income' AND account_id IS NOT NULL AND card_id IS NULL "
        'AND to_account_id IS NULL AND personal_debt_id IS NULL) OR '
        "(kind = 'transfer' AND account_id IS NOT NULL "
        'AND to_account_id IS NOT NULL AND account_id <> to_account_id '
        'AND card_id IS NULL AND personal_debt_id IS NULL) OR '
        "(kind = 'card_payment' AND account_id IS NOT NULL "
        'AND card_id IS NOT NULL AND to_account_id IS NULL '
        'AND personal_debt_id IS NULL) OR '
        "(kind = 'debt_payment' AND account_id IS NOT NULL "
        'AND personal_debt_id IS NOT NULL AND card_id IS NULL '
        'AND to_account_id IS NULL))',
  ];
}

@DataClassName('InstallmentPurchase')
class InstallmentPurchases extends Table with SyncColumns {
  TextColumn get cardId => text().references(Cards, #id)();
  TextColumn get categoryId => text().references(Categories, #id)();
  TextColumn get note => text().nullable()();
  IntColumn get totalKurus => integer()();
  IntColumn get installmentCount => integer().named('count')();
  TextColumn get purchaseDate => text().map(const DateOnlyConverter())();

  @override
  List<String> get customConstraints => [
    'CHECK (total_kurus > 0)',
    'CHECK (count BETWEEN 2 AND 36)',
  ];
}

@DataClassName('CardStatement')
@TableIndex.sql(
  'CREATE UNIQUE INDEX statement_cycle ON card_statements (card_id, cut_date) '
  'WHERE deleted_at IS NULL',
)
class CardStatements extends Table with SyncColumns {
  TextColumn get cardId => text().references(Cards, #id)();
  TextColumn get cutDate => text().map(const DateOnlyConverter())();
  IntColumn get amountKurus => integer()();
}

@DataClassName('RecurringRule')
class RecurringRules extends Table with SyncColumns {
  /// income | expense
  TextColumn get kind => text()();
  TextColumn get name => text()();
  IntColumn get amountKurus => integer()();
  BoolColumn get isVariable => boolean()();

  /// weekly | monthly | quarterly | yearly | custom
  TextColumn get frequency => text()();

  /// 1 = Monday.
  IntColumn get weekday => integer().nullable()();

  /// 1–31, or 0 for the last day of the month.
  IntColumn get dayOfMonth => integer().nullable()();
  IntColumn get anchorMonth => integer().nullable()();
  IntColumn get intervalCount => integer().nullable()();

  /// day | week | month
  TextColumn get intervalUnit => text().nullable()();
  TextColumn get startDate => text().map(const DateOnlyConverter())();

  /// never | until | count
  TextColumn get endKind => text()();
  TextColumn get endDate => text().nullable().map(const DateOnlyConverter())();
  IntColumn get endCount => integer().nullable()();
  BoolColumn get autoPost => boolean()();
  BoolColumn get remind => boolean()();
  DateTimeColumn get pausedAt => dateTime().nullable()();
  TextColumn get accountId => text().nullable().references(Accounts, #id)();
  TextColumn get cardId => text().nullable().references(Cards, #id)();
  TextColumn get categoryId => text().references(Categories, #id)();
  TextColumn get loanId => text().nullable().references(Loans, #id)();
  TextColumn get generatedThrough =>
      text().nullable().map(const DateOnlyConverter())();

  @override
  List<String> get customConstraints => [
    "CHECK (kind IN ('income', 'expense'))",
    "CHECK (frequency IN "
        "('weekly', 'monthly', 'quarterly', 'yearly', 'custom'))",
    "CHECK (end_kind IN ('never', 'until', 'count'))",
    "CHECK ((kind = 'expense' AND (account_id IS NULL) <> (card_id IS NULL)) "
        "OR (kind = 'income' AND account_id IS NOT NULL AND card_id IS NULL))",
  ];
}

@DataClassName('Loan')
class Loans extends Table with SyncColumns {
  TextColumn get name => text()();
  TextColumn get bankName => text().nullable()();
  IntColumn get installmentKurus => integer()();
  IntColumn get totalCount => integer()();
  IntColumn get paidAtStart => integer()();
  IntColumn get paymentDay => integer()();
  TextColumn get accountId => text().nullable().references(Accounts, #id)();
  TextColumn get cardId => text().nullable().references(Cards, #id)();
  DateTimeColumn get closedAt => dateTime().nullable()();

  @override
  List<String> get customConstraints => [
    'CHECK ((account_id IS NULL) <> (card_id IS NULL))',
  ];
}

@DataClassName('PersonalDebt')
class PersonalDebts extends Table with SyncColumns {
  TextColumn get personName => text()();
  IntColumn get totalKurus => integer()();
  IntColumn get paidAtStartKurus => integer().withDefault(const Constant(0))();
  DateTimeColumn get closedAt => dateTime().nullable()();
}

@DataClassName('Setting')
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// A savings goal: money set aside toward a target (spec: savings).
@DataClassName('SavingsGoal')
class SavingsGoals extends Table with SyncColumns {
  TextColumn get name => text()();
  IntColumn get targetKurus => integer()();

  /// active | used
  TextColumn get status => text().withDefault(const Constant('active'))();
  DateTimeColumn get closedAt => dateTime().nullable()();

  @override
  List<String> get customConstraints => [
    'CHECK (target_kurus > 0)',
    "CHECK (status IN ('active', 'used'))",
  ];
}

/// A product on the wish list; with [isGoal] it also collects set-asides.
@DataClassName('WishItem')
class WishItems extends Table with SyncColumns {
  TextColumn get name => text()();
  IntColumn get priceKurus => integer()();

  /// A need (true) or a want (false).
  BoolColumn get need => boolean()();
  TextColumn get link => text().nullable()();
  TextColumn get note => text().nullable()();
  BoolColumn get isGoal => boolean()();

  /// active | bought | dropped
  TextColumn get status => text().withDefault(const Constant('active'))();
  DateTimeColumn get closedAt => dateTime().nullable()();

  /// What the purchase cost.
  IntColumn get boughtKurus => integer().nullable()();

  /// The purchase: a single expense, or an installment purchase.
  TextColumn get movementId => text().nullable().references(Movements, #id)();
  TextColumn get purchaseId =>
      text().nullable().references(InstallmentPurchases, #id)();

  @override
  List<String> get customConstraints => [
    'CHECK (price_kurus > 0)',
    "CHECK (status IN ('active', 'bought', 'dropped'))",
    'CHECK (movement_id IS NULL OR purchase_id IS NULL)',
  ];
}

/// Money held for one goal or wish item in one account. A negative amount
/// takes money back. Nothing here changes a balance.
@DataClassName('SetAside')
class SetAsides extends Table with SyncColumns {
  TextColumn get goalId => text().nullable().references(SavingsGoals, #id)();
  TextColumn get wishItemId => text().nullable().references(WishItems, #id)();
  TextColumn get accountId => text().references(Accounts, #id)();
  IntColumn get amountKurus => integer()();
  TextColumn get date => text().map(const DateOnlyConverter())();

  /// The transfer written by "Başka hesaba aktar".
  @ReferenceName('setAsideTransfers')
  TextColumn get transferId => text().nullable().references(Movements, #id)();

  @override
  List<String> get customConstraints => [
    'CHECK (amount_kurus <> 0)',
    'CHECK ((goal_id IS NULL) <> (wish_item_id IS NULL))',
  ];
}

// The tables below stay on the device: no backup file holds them.

/// What sync knows about one record.
@DataClassName('SyncEntry')
class SyncEntries extends Table {
  /// The name of the record's table.
  TextColumn get kind => text()();
  TextColumn get recordId => text()();

  /// The server's number for the record; null until it has one.
  IntColumn get serverNo => integer().nullable()();

  /// A change here is still to be sent.
  BoolColumn get waiting => boolean()();
  IntColumn get version => integer().withDefault(const Constant(1))();

  /// The record's own `updatedAt`, in milliseconds.
  IntColumn get changedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {kind, recordId};
}

/// Where sync stands on this device.
@DataClassName('SyncStateRow')
class SyncState extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// A copy the app took by itself, to go back to.
@DataClassName('AutoBackup')
class AutoBackups extends Table {
  TextColumn get id => text().clientDefault(newId)();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get reason => text()();
  BlobColumn get content => blob()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
