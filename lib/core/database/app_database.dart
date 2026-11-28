import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:uuid/uuid.dart';

import '../financial_engine/credit_card_engine.dart';
import 'tables.dart';

part 'app_database.g.dart';

const _uuid = Uuid();

@DriftDatabase(
  tables: [
    Accounts,
    CreditCardProfiles,
    Categories,
    Transactions,
    InstallmentPlans,
    InstallmentItems,
    Loans,
    KmhProfiles,
    KmhEntries,
    PersonalDebts,
    PersonalDebtPayments,
    Budgets,
    RecurringRules,
    SavingsGoals,
    AssetHoldings,
    SyncOutbox,
    AppSettings,
    MerchantRules,
    SavingsMoves,
    PurchaseQueue,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 4;

  static QueryExecutor _openConnection() {
    // Mobilde (Android/iOS) yerel SQLite dosyası, web'de ise
    // tarayıcının OPFS/IndexedDB depolaması üzerinde sqlite3.wasm kullanılır.
    return driftDatabase(
      name: 'melfi_db',
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
      ),
    );
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _seedDefaultCategories();
      await _seedDefaultAccounts();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(recurringRules, recurringRules.kind);
        await m.addColumn(recurringRules, recurringRules.cancelledAt);
        await m.addColumn(transactions, transactions.needsReview);
        await m.createTable(merchantRules);
        await customStatement(
          "UPDATE recurring_rules SET kind = 'income' WHERE type = 'income'",
        );
      }
      if (from < 3) {
        await m.addColumn(creditCardProfiles, creditCardProfiles.last4);
      }
      if (from < 4) {
        await m.createTable(savingsMoves);
        await m.createTable(purchaseQueue);
      }
    },
  );

  Future<void> _seedDefaultCategories() async {
    final now = DateTime.now();
    final defaults = <CategoriesCompanion>[
      // Gelir Kategorileri
      CategoriesCompanion.insert(
        id: 'cat_inc_salary',
        name: 'Maaş',
        kind: 'income',
        iconCodePoint: 0xe0b2, // account_balance_wallet
        colorHex: 0xFF059669,
        isSystem: const Value(true),
        updatedAt: now,
      ),
      CategoriesCompanion.insert(
        id: 'cat_inc_freelance',
        name: 'Ek Gelir / Prim',
        kind: 'income',
        iconCodePoint: 0xe8e5, // trending_up
        colorHex: 0xFF10B981,
        isSystem: const Value(true),
        updatedAt: now,
      ),
      CategoriesCompanion.insert(
        id: 'cat_inc_interest',
        name: 'Faiz / Yatırım Getirisi',
        kind: 'income',
        iconCodePoint: 0xe263, // savings
        colorHex: 0xFF0D9488,
        isSystem: const Value(true),
        updatedAt: now,
      ),
      // Gider Kategorileri
      CategoriesCompanion.insert(
        id: 'cat_exp_market',
        name: 'Market & Gıda',
        kind: 'expense',
        iconCodePoint: 0xe59c, // shopping_cart
        colorHex: 0xFFF59E0B,
        isSystem: const Value(true),
        updatedAt: now,
      ),
      CategoriesCompanion.insert(
        id: 'cat_exp_housing',
        name: 'Kira & Aidat',
        kind: 'expense',
        iconCodePoint: 0xe318, // home
        colorHex: 0xFF6366F1,
        isSystem: const Value(true),
        updatedAt: now,
      ),
      CategoriesCompanion.insert(
        id: 'cat_exp_bills',
        name: 'Faturalar & Abonelik',
        kind: 'expense',
        iconCodePoint: 0xe53f, // receipt_long
        colorHex: 0xFF0284C7,
        isSystem: const Value(true),
        updatedAt: now,
      ),
      CategoriesCompanion.insert(
        id: 'cat_exp_dining',
        name: 'Yeme İçme & Kafe',
        kind: 'expense',
        iconCodePoint: 0xe532, // restaurant
        colorHex: 0xFFEC4899,
        isSystem: const Value(true),
        updatedAt: now,
      ),
      CategoriesCompanion.insert(
        id: 'cat_exp_transport',
        name: 'Ulaşım & Akaryakıt',
        kind: 'expense',
        iconCodePoint: 0xe1d7, // directions_car
        colorHex: 0xFF8B5CF6,
        isSystem: const Value(true),
        updatedAt: now,
      ),
      CategoriesCompanion.insert(
        id: 'cat_exp_shopping',
        name: 'Alışveriş & Teknoloji',
        kind: 'expense',
        iconCodePoint: 0xe59a, // shopping_bag
        colorHex: 0xFFEF4444,
        isSystem: const Value(true),
        updatedAt: now,
      ),
      CategoriesCompanion.insert(
        id: 'cat_exp_health',
        name: 'Sağlık & Kişisel Bakım',
        kind: 'expense',
        iconCodePoint: 0xe396, // local_hospital
        colorHex: 0xFF14B8A6,
        isSystem: const Value(true),
        updatedAt: now,
      ),
      CategoriesCompanion.insert(
        id: 'cat_exp_interest',
        name: 'Faiz & Banka Masrafı',
        kind: 'expense',
        iconCodePoint: 0xe040, // account_balance
        colorHex: 0xFFDC2626,
        isSystem: const Value(true),
        updatedAt: now,
      ),
      CategoriesCompanion.insert(
        id: 'cat_exp_other',
        name: 'Diğer Giderler',
        kind: 'expense',
        iconCodePoint: 0xe148, // category
        colorHex: 0xFF64748B,
        isSystem: const Value(true),
        updatedAt: now,
      ),
    ];

    await batch((b) {
      b.insertAll(categories, defaults, mode: InsertMode.insertOrIgnore);
    });
  }

  Future<void> _seedDefaultAccounts() async {
    final now = DateTime.now();
    await batch((b) {
      b.insertAll(accounts, [
        AccountsCompanion.insert(
          id: 'acc_cash_try',
          name: 'Nakit Cüzdan',
          type: 'cash',
          bankName: const Value('Nakit'),
          balanceKurus: const Value(0),
          colorHex: const Value(0xFF059669),
          createdAt: now,
          updatedAt: now,
        ),
        AccountsCompanion.insert(
          id: 'acc_isbank_checking',
          name: 'İş Bankası Vadesiz',
          type: 'checking',
          bankName: const Value('İş Bankası'),
          balanceKurus: const Value(0),
          colorHex: const Value(0xFF1D4ED8),
          createdAt: now,
          updatedAt: now,
        ),
        AccountsCompanion.insert(
          id: 'acc_ziraat_checking',
          name: 'Ziraat Vadesiz',
          type: 'checking',
          bankName: const Value('Ziraat Bankası'),
          balanceKurus: const Value(0),
          colorHex: const Value(0xFFDC2626),
          createdAt: now,
          updatedAt: now,
        ),
      ], mode: InsertMode.insertOrIgnore);
    });
  }

  // ==================== SYNC OUTBOX ====================

  Future<void> enqueueSync({
    required String tableName,
    required String recordId,
    required String operation,
    required Map<String, dynamic> payload,
  }) async {
    await into(syncOutbox).insert(
      SyncOutboxCompanion.insert(
        id: _uuid.v4(),
        tableNameCol: tableName,
        recordId: recordId,
        operation: operation,
        payloadJson: jsonEncode(payload),
        createdAt: DateTime.now(),
      ),
    );
  }

  Stream<int> watchPendingSyncCount() {
    final countExp = syncOutbox.id.count();
    final query = selectOnly(syncOutbox)..addColumns([countExp]);
    return query.watchSingle().map((row) => row.read(countExp) ?? 0);
  }

  // ==================== ACCOUNTS ====================

  Stream<List<Account>> watchActiveAccounts() {
    return (select(accounts)
          ..where((t) => t.deletedAt.isNull() & t.isArchived.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .watch();
  }

  Future<String> createAccount({
    required String name,
    required String type,
    String? bankName,
    String currency = 'TRY',
    int balanceKurus = 0,
    int colorHex = 0xFF0F766E,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now();
    await into(accounts).insert(
      AccountsCompanion.insert(
        id: id,
        name: name,
        type: type,
        bankName: Value(bankName),
        currency: Value(currency),
        balanceKurus: Value(balanceKurus),
        colorHex: Value(colorHex),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await enqueueSync(
      tableName: 'accounts',
      recordId: id,
      operation: 'upsert',
      payload: {
        'id': id,
        'name': name,
        'type': type,
        'bank_name': bankName,
        'currency': currency,
        'balance_kurus': balanceKurus,
        'color_hex': colorHex,
        'is_archived': false,
        'created_at': now.toUtc().toIso8601String(),
        'updated_at': now.toUtc().toIso8601String(),
      },
    );
    return id;
  }

  Future<void> adjustAccountBalance(String accountId, int deltaKurus) async {
    final acc = await (select(
      accounts,
    )..where((t) => t.id.equals(accountId))).getSingleOrNull();
    if (acc == null) return;
    final now = DateTime.now();
    final newBalance = acc.balanceKurus + deltaKurus;
    await (update(accounts)..where((t) => t.id.equals(accountId))).write(
      AccountsCompanion(balanceKurus: Value(newBalance), updatedAt: Value(now)),
    );
    await enqueueSync(
      tableName: 'accounts',
      recordId: accountId,
      operation: 'upsert',
      payload: {
        'id': accountId,
        'name': acc.name,
        'type': acc.type,
        'bank_name': acc.bankName,
        'currency': acc.currency,
        'balance_kurus': newBalance,
        'color_hex': acc.colorHex,
        'is_archived': acc.isArchived,
        'created_at': acc.createdAt.toUtc().toIso8601String(),
        'updated_at': now.toUtc().toIso8601String(),
      },
    );
  }

  // ==================== CATEGORIES ====================

  Stream<List<Category>> watchCategories({String? kind}) {
    final query = select(categories)..where((t) => t.deletedAt.isNull());
    if (kind != null) {
      query.where((t) => t.kind.equals(kind));
    }
    query.orderBy([(t) => OrderingTerm.asc(t.name)]);
    return query.watch();
  }

  // ==================== TRANSACTIONS ====================

  Stream<List<Transaction>> watchRecentTransactions({int limit = 100}) {
    return (select(transactions)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)])
          ..limit(limit))
        .watch();
  }

  Stream<List<Transaction>> watchTransactionsForMonth(int year, int month) {
    final start = DateTime(year, month, 1);
    final end = DateTime(year, month + 1, 1);
    return (select(transactions)
          ..where(
            (t) =>
                t.deletedAt.isNull() &
                t.occurredAt.isBiggerOrEqualValue(start) &
                t.occurredAt.isSmallerThanValue(end),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)]))
        .watch();
  }

  Future<bool> hasImportHash(String hash) async {
    final existing =
        await (select(transactions)
              ..where((t) => t.importHash.equals(hash) & t.deletedAt.isNull())
              ..limit(1))
            .getSingleOrNull();
    return existing != null;
  }

  Future<String> recordTransaction({
    required String accountId,
    required String type,
    required int amountKurus,
    required DateTime occurredAt,
    required String description,
    String? categoryId,
    String? counterpartyAccountId,
    String? note,
    bool isFixed = false,
    String? installmentPlanId,
    int? installmentNumber,
    String? importHash,
    bool needsReview = false,
    bool updateAccountBalances = true,
  }) async {
    return transaction(() async {
      final id = _uuid.v4();
      final now = DateTime.now();

      await into(transactions).insert(
        TransactionsCompanion.insert(
          id: id,
          accountId: accountId,
          counterpartyAccountId: Value(counterpartyAccountId),
          categoryId: Value(categoryId),
          type: type,
          amountKurus: amountKurus,
          occurredAt: occurredAt,
          description: description,
          note: Value(note),
          isFixed: Value(isFixed),
          installmentPlanId: Value(installmentPlanId),
          installmentNumber: Value(installmentNumber),
          importHash: Value(importHash),
          needsReview: Value(needsReview),
          createdAt: now,
          updatedAt: now,
        ),
      );

      if (updateAccountBalances) {
        if (type == 'income') {
          await adjustAccountBalance(accountId, amountKurus);
        } else if (type == 'expense' || type == 'interest') {
          await adjustAccountBalance(accountId, -amountKurus);
        } else if ((type == 'transfer' || type == 'card_payment') &&
            counterpartyAccountId != null) {
          // accountId -> kaynak (vadesiz), counterpartyAccountId -> hedef (kart veya başka hesap)
          await adjustAccountBalance(accountId, -amountKurus);
          await adjustAccountBalance(counterpartyAccountId, amountKurus);
        }
      }

      await enqueueSync(
        tableName: 'transactions',
        recordId: id,
        operation: 'upsert',
        payload: {
          'id': id,
          'account_id': accountId,
          'counterparty_account_id': counterpartyAccountId,
          'category_id': categoryId,
          'type': type,
          'amount_kurus': amountKurus,
          'occurred_at': occurredAt.toUtc().toIso8601String(),
          'description': description,
          'note': note,
          'is_fixed': isFixed,
          'installment_plan_id': installmentPlanId,
          'installment_number': installmentNumber,
          'import_hash': importHash,
          'needs_review': needsReview,
          'created_at': now.toUtc().toIso8601String(),
          'updated_at': now.toUtc().toIso8601String(),
        },
      );

      return id;
    });
  }

  Stream<List<Transaction>> watchReviewInbox() {
    return (select(transactions)
          ..where((t) => t.needsReview.equals(true) & t.deletedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm.desc(t.occurredAt),
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .watch();
  }

  Stream<int> watchReviewCount() {
    final countExp = transactions.id.count();
    final query = selectOnly(transactions)
      ..addColumns([countExp])
      ..where(
        transactions.needsReview.equals(true) & transactions.deletedAt.isNull(),
      );
    return query.watchSingle().map((row) => row.read(countExp) ?? 0);
  }

  Future<void> confirmReview(
    String transactionId, {
    required String categoryId,
  }) async {
    await transaction(() async {
      final tx = await (select(
        transactions,
      )..where((t) => t.id.equals(transactionId))).getSingleOrNull();
      if (tx == null || tx.deletedAt != null) return;

      final now = DateTime.now();
      await (update(
        transactions,
      )..where((t) => t.id.equals(transactionId))).write(
        TransactionsCompanion(
          categoryId: Value(categoryId),
          needsReview: const Value(false),
          updatedAt: Value(now),
        ),
      );

      await enqueueSync(
        tableName: 'transactions',
        recordId: transactionId,
        operation: 'upsert',
        payload: {
          'id': tx.id,
          'account_id': tx.accountId,
          'counterparty_account_id': tx.counterpartyAccountId,
          'category_id': categoryId,
          'type': tx.type,
          'amount_kurus': tx.amountKurus,
          'occurred_at': tx.occurredAt.toUtc().toIso8601String(),
          'description': tx.description,
          'note': tx.note,
          'is_fixed': tx.isFixed,
          'installment_plan_id': tx.installmentPlanId,
          'installment_number': tx.installmentNumber,
          'import_hash': tx.importHash,
          'needs_review': false,
          'created_at': tx.createdAt.toUtc().toIso8601String(),
          'updated_at': now.toUtc().toIso8601String(),
        },
      );
    });
  }

  Future<void> setTransactionsNeedReview(List<String> ids) async {
    if (ids.isEmpty) return;
    await transaction(() async {
      final txs = await (select(
        transactions,
      )..where((t) => t.id.isIn(ids) & t.deletedAt.isNull())).get();
      if (txs.isEmpty) return;

      final now = DateTime.now();
      await (update(
        transactions,
      )..where((t) => t.id.isIn(ids) & t.deletedAt.isNull())).write(
        TransactionsCompanion(
          needsReview: const Value(true),
          updatedAt: Value(now),
        ),
      );

      for (final tx in txs) {
        await enqueueSync(
          tableName: 'transactions',
          recordId: tx.id,
          operation: 'upsert',
          payload: {
            'id': tx.id,
            'account_id': tx.accountId,
            'counterparty_account_id': tx.counterpartyAccountId,
            'category_id': tx.categoryId,
            'type': tx.type,
            'amount_kurus': tx.amountKurus,
            'occurred_at': tx.occurredAt.toUtc().toIso8601String(),
            'description': tx.description,
            'note': tx.note,
            'is_fixed': tx.isFixed,
            'installment_plan_id': tx.installmentPlanId,
            'installment_number': tx.installmentNumber,
            'import_hash': tx.importHash,
            'needs_review': true,
            'created_at': tx.createdAt.toUtc().toIso8601String(),
            'updated_at': now.toUtc().toIso8601String(),
          },
        );
      }
    });
  }

  Future<void> softDeleteTransaction(String id) async {
    await transaction(() async {
      final tx = await (select(
        transactions,
      )..where((t) => t.id.equals(id))).getSingleOrNull();
      if (tx == null || tx.deletedAt != null) return;

      final now = DateTime.now();
      await (update(transactions)..where((t) => t.id.equals(id))).write(
        TransactionsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );

      // Bakiyeyi geri al
      if (tx.type == 'income') {
        await adjustAccountBalance(tx.accountId, -tx.amountKurus);
      } else if (tx.type == 'expense' || tx.type == 'interest') {
        await adjustAccountBalance(tx.accountId, tx.amountKurus);
      } else if ((tx.type == 'transfer' || tx.type == 'card_payment') &&
          tx.counterpartyAccountId != null) {
        await adjustAccountBalance(tx.accountId, tx.amountKurus);
        await adjustAccountBalance(tx.counterpartyAccountId!, -tx.amountKurus);
      }

      await enqueueSync(
        tableName: 'transactions',
        recordId: id,
        operation: 'delete',
        payload: {
          'id': id,
          'needs_review': tx.needsReview,
          'deleted_at': now.toUtc().toIso8601String(),
          'updated_at': now.toUtc().toIso8601String(),
        },
      );
    });
  }

  Future<void> restoreTransaction(String id) async {
    await transaction(() async {
      final tx = await (select(
        transactions,
      )..where((t) => t.id.equals(id))).getSingleOrNull();
      if (tx == null || tx.deletedAt == null) return;

      final now = DateTime.now();
      await (update(transactions)..where((t) => t.id.equals(id))).write(
        TransactionsCompanion(
          deletedAt: const Value(null),
          updatedAt: Value(now),
        ),
      );

      // Bakiye etkisini geri uygula
      if (tx.type == 'income') {
        await adjustAccountBalance(tx.accountId, tx.amountKurus);
      } else if (tx.type == 'expense' || tx.type == 'interest') {
        await adjustAccountBalance(tx.accountId, -tx.amountKurus);
      } else if ((tx.type == 'transfer' || tx.type == 'card_payment') &&
          tx.counterpartyAccountId != null) {
        await adjustAccountBalance(tx.accountId, -tx.amountKurus);
        await adjustAccountBalance(tx.counterpartyAccountId!, tx.amountKurus);
      }

      await enqueueSync(
        tableName: 'transactions',
        recordId: id,
        operation: 'upsert',
        payload: {
          'id': tx.id,
          'account_id': tx.accountId,
          'counterparty_account_id': tx.counterpartyAccountId,
          'category_id': tx.categoryId,
          'type': tx.type,
          'amount_kurus': tx.amountKurus,
          'occurred_at': tx.occurredAt.toUtc().toIso8601String(),
          'description': tx.description,
          'note': tx.note,
          'is_fixed': tx.isFixed,
          'installment_plan_id': tx.installmentPlanId,
          'installment_number': tx.installmentNumber,
          'import_hash': tx.importHash,
          'needs_review': tx.needsReview,
          'deleted_at': null,
          'created_at': tx.createdAt.toUtc().toIso8601String(),
          'updated_at': now.toUtc().toIso8601String(),
        },
      );
    });
  }

  // ==================== CREDIT CARDS ====================

  Stream<List<(Account, CreditCardProfile)>> watchCreditCards() {
    final query = select(accounts).join([
      innerJoin(
        creditCardProfiles,
        creditCardProfiles.accountId.equalsExp(accounts.id),
      ),
    ])..where(accounts.deletedAt.isNull() & accounts.isArchived.equals(false));

    return query.watch().map(
      (rows) => rows
          .map((r) => (r.readTable(accounts), r.readTable(creditCardProfiles)))
          .toList(),
    );
  }

  static final RegExp _last4Pattern = RegExp(r'^\d{4}$');

  static void _validateLast4(String? last4) {
    if (last4 != null && !_last4Pattern.hasMatch(last4)) {
      throw ArgumentError.value(
        last4,
        'last4',
        'Son 4 hane tam olarak 4 rakam olmalıdır.',
      );
    }
  }

  Future<String> createCreditCard({
    required String name,
    required String bankName,
    required int creditLimitKurus,
    required int currentDebtKurus,
    required int closingDay,
    required int dueDay,
    required double minPaymentRate,
    required double contractualMonthlyRate,
    required double overdueMonthlyRate,
    double kkdfRate = 0.15,
    double bsmvRate = 0.15,
    int colorHex = 0xFF1E3A8A,
    String? last4,
  }) async {
    _validateLast4(last4);
    return transaction(() async {
      final accountId = await createAccount(
        name: name,
        type: 'credit_card',
        bankName: bankName,
        balanceKurus: -currentDebtKurus.abs(),
        colorHex: colorHex,
      );
      final now = DateTime.now();
      await into(creditCardProfiles).insert(
        CreditCardProfilesCompanion.insert(
          accountId: accountId,
          creditLimitKurus: creditLimitKurus,
          closingDay: closingDay,
          dueDay: dueDay,
          minPaymentRate: Value(minPaymentRate),
          contractualMonthlyRate: Value(contractualMonthlyRate),
          overdueMonthlyRate: Value(overdueMonthlyRate),
          kkdfRate: Value(kkdfRate),
          bsmvRate: Value(bsmvRate),
          last4: Value(last4),
          updatedAt: now,
        ),
      );
      await enqueueSync(
        tableName: 'credit_card_profiles',
        recordId: accountId,
        operation: 'upsert',
        payload: {
          'account_id': accountId,
          'credit_limit_kurus': creditLimitKurus,
          'closing_day': closingDay,
          'due_day': dueDay,
          'min_payment_rate': minPaymentRate,
          'contractual_monthly_rate': contractualMonthlyRate,
          'overdue_monthly_rate': overdueMonthlyRate,
          'kkdf_rate': kkdfRate,
          'bsmv_rate': bsmvRate,
          'last4': last4,
          'updated_at': now.toUtc().toIso8601String(),
        },
      );
      return accountId;
    });
  }

  Future<void> updateCreditCard(
    String accountId, {
    String? name,
    String? bankName,
    int? colorHex,
    String? last4,
    int? creditLimitKurus,
    int? closingDay,
    int? dueDay,
  }) async {
    _validateLast4(last4);
    await transaction(() async {
      final acc = await (select(
        accounts,
      )..where((t) => t.id.equals(accountId))).getSingleOrNull();
      final profile = await (select(
        creditCardProfiles,
      )..where((t) => t.accountId.equals(accountId))).getSingleOrNull();
      if (acc == null || profile == null) return;

      final now = DateTime.now();

      final hasAccountUpdate =
          name != null || bankName != null || colorHex != null;
      if (hasAccountUpdate) {
        final nextName = name ?? acc.name;
        final nextBankName = bankName ?? acc.bankName;
        final nextColorHex = colorHex ?? acc.colorHex;
        await (update(accounts)..where((t) => t.id.equals(accountId))).write(
          AccountsCompanion(
            name: name != null ? Value(name) : const Value.absent(),
            bankName: bankName != null ? Value(bankName) : const Value.absent(),
            colorHex: colorHex != null ? Value(colorHex) : const Value.absent(),
            updatedAt: Value(now),
          ),
        );
        await enqueueSync(
          tableName: 'accounts',
          recordId: accountId,
          operation: 'upsert',
          payload: {
            'id': accountId,
            'name': nextName,
            'type': acc.type,
            'bank_name': nextBankName,
            'currency': acc.currency,
            'balance_kurus': acc.balanceKurus,
            'color_hex': nextColorHex,
            'is_archived': acc.isArchived,
            'created_at': acc.createdAt.toUtc().toIso8601String(),
            'updated_at': now.toUtc().toIso8601String(),
          },
        );
      }

      final hasProfileUpdate =
          last4 != null ||
          creditLimitKurus != null ||
          closingDay != null ||
          dueDay != null;
      if (hasProfileUpdate) {
        final nextLimit = creditLimitKurus ?? profile.creditLimitKurus;
        final nextClosing = closingDay ?? profile.closingDay;
        final nextDue = dueDay ?? profile.dueDay;
        final nextLast4 = last4 ?? profile.last4;
        await (update(
          creditCardProfiles,
        )..where((t) => t.accountId.equals(accountId))).write(
          CreditCardProfilesCompanion(
            creditLimitKurus: creditLimitKurus != null
                ? Value(creditLimitKurus)
                : const Value.absent(),
            closingDay: closingDay != null
                ? Value(closingDay)
                : const Value.absent(),
            dueDay: dueDay != null ? Value(dueDay) : const Value.absent(),
            last4: last4 != null ? Value(last4) : const Value.absent(),
            updatedAt: Value(now),
          ),
        );
        await enqueueSync(
          tableName: 'credit_card_profiles',
          recordId: accountId,
          operation: 'upsert',
          payload: {
            'account_id': accountId,
            'credit_limit_kurus': nextLimit,
            'closing_day': nextClosing,
            'due_day': nextDue,
            'min_payment_rate': profile.minPaymentRate,
            'contractual_monthly_rate': profile.contractualMonthlyRate,
            'overdue_monthly_rate': profile.overdueMonthlyRate,
            'kkdf_rate': profile.kkdfRate,
            'bsmv_rate': profile.bsmvRate,
            'last4': nextLast4,
            'updated_at': now.toUtc().toIso8601String(),
          },
        );
      }
    });
  }

  Future<String> recordCardPayment({
    required String fromAccountId,
    required String cardAccountId,
    required int amountKurus,
    DateTime? at,
  }) async {
    if (amountKurus <= 0) {
      throw ArgumentError.value(
        amountKurus,
        'amountKurus',
        'Ödeme tutarı pozitif olmalıdır.',
      );
    }
    final card = await (select(
      accounts,
    )..where((t) => t.id.equals(cardAccountId))).getSingleOrNull();
    final description = card != null ? '${card.name} ödemesi' : 'Kart ödemesi';
    return recordTransaction(
      accountId: fromAccountId,
      counterpartyAccountId: cardAccountId,
      type: 'card_payment',
      amountKurus: amountKurus,
      occurredAt: at ?? DateTime.now(),
      description: description,
    );
  }

  Future<String> createInstallmentPurchase({
    required String cardAccountId,
    required String description,
    required int totalAmountKurus,
    required int installmentCount,
    required DateTime purchaseDate,
    String? categoryId,
  }) async {
    return transaction(() async {
      final profile = await (select(
        creditCardProfiles,
      )..where((t) => t.accountId.equals(cardAccountId))).getSingle();

      final planId = _uuid.v4();
      final now = DateTime.now();

      await into(installmentPlans).insert(
        InstallmentPlansCompanion.insert(
          id: planId,
          accountId: cardAccountId,
          categoryId: Value(categoryId),
          description: description,
          totalAmountKurus: totalAmountKurus,
          installmentCount: installmentCount,
          purchaseDate: purchaseDate,
          createdAt: now,
          updatedAt: now,
        ),
      );

      final generated = CreditCardEngine.generateInstallments(
        totalKurus: totalAmountKurus,
        installmentCount: installmentCount,
        purchaseDate: purchaseDate,
        closingDay: profile.closingDay,
        dueDay: profile.dueDay,
      );

      for (final item in generated) {
        final itemId = _uuid.v4();
        await into(installmentItems).insert(
          InstallmentItemsCompanion.insert(
            id: itemId,
            planId: planId,
            accountId: cardAccountId,
            installmentNumber: item.installmentNumber,
            totalInstallments: item.totalInstallments,
            amountKurus: item.amountKurus,
            statementMonth: item.statementMonth,
            updatedAt: now,
          ),
        );
      }

      // Kart toplam limit/borç etkisini tek seferde yansıt ve işlem geçmişine ekle.
      await recordTransaction(
        accountId: cardAccountId,
        type: 'expense',
        amountKurus: totalAmountKurus,
        occurredAt: purchaseDate,
        description: installmentCount > 1
            ? '$description ($installmentCount Taksit)'
            : description,
        categoryId: categoryId,
        installmentPlanId: planId,
        installmentNumber: 1,
      );

      return planId;
    });
  }

  Future<void> deleteInstallmentPurchase(String planId) async {
    await transaction(() async {
      final plan = await (select(
        installmentPlans,
      )..where((t) => t.id.equals(planId))).getSingleOrNull();
      if (plan == null || plan.deletedAt != null) return;

      final now = DateTime.now();

      await (update(installmentPlans)..where((t) => t.id.equals(planId))).write(
        InstallmentPlansCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );

      final items = await (select(
        installmentItems,
      )..where((t) => t.planId.equals(planId) & t.deletedAt.isNull())).get();
      await (update(
        installmentItems,
      )..where((t) => t.planId.equals(planId) & t.deletedAt.isNull())).write(
        InstallmentItemsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );

      final txs =
          await (select(transactions)..where(
                (t) =>
                    t.installmentPlanId.equals(planId) & t.deletedAt.isNull(),
              ))
              .get();
      for (final tx in txs) {
        await softDeleteTransaction(tx.id);
      }

      await enqueueSync(
        tableName: 'installment_plans',
        recordId: planId,
        operation: 'delete',
        payload: {
          'id': planId,
          'deleted_at': now.toUtc().toIso8601String(),
          'updated_at': now.toUtc().toIso8601String(),
        },
      );

      for (final item in items) {
        await enqueueSync(
          tableName: 'installment_items',
          recordId: item.id,
          operation: 'delete',
          payload: {
            'id': item.id,
            'deleted_at': now.toUtc().toIso8601String(),
            'updated_at': now.toUtc().toIso8601String(),
          },
        );
      }
    });
  }

  Future<void> restoreInstallmentPurchase(String planId) async {
    await transaction(() async {
      final plan = await (select(
        installmentPlans,
      )..where((t) => t.id.equals(planId))).getSingleOrNull();
      if (plan == null || plan.deletedAt == null) return;

      final now = DateTime.now();

      await (update(installmentPlans)..where((t) => t.id.equals(planId))).write(
        InstallmentPlansCompanion(
          deletedAt: const Value(null),
          updatedAt: Value(now),
        ),
      );

      final items = await (select(
        installmentItems,
      )..where((t) => t.planId.equals(planId) & t.deletedAt.isNotNull())).get();
      await (update(
        installmentItems,
      )..where((t) => t.planId.equals(planId) & t.deletedAt.isNotNull())).write(
        InstallmentItemsCompanion(
          deletedAt: const Value(null),
          updatedAt: Value(now),
        ),
      );

      final txs =
          await (select(transactions)..where(
                (t) =>
                    t.installmentPlanId.equals(planId) &
                    t.deletedAt.isNotNull(),
              ))
              .get();
      for (final tx in txs) {
        await restoreTransaction(tx.id);
      }

      await enqueueSync(
        tableName: 'installment_plans',
        recordId: planId,
        operation: 'upsert',
        payload: {
          'id': plan.id,
          'account_id': plan.accountId,
          'category_id': plan.categoryId,
          'description': plan.description,
          'total_amount_kurus': plan.totalAmountKurus,
          'installment_count': plan.installmentCount,
          'purchase_date': plan.purchaseDate.toUtc().toIso8601String(),
          'created_at': plan.createdAt.toUtc().toIso8601String(),
          'updated_at': now.toUtc().toIso8601String(),
          'deleted_at': null,
        },
      );

      for (final item in items) {
        await enqueueSync(
          tableName: 'installment_items',
          recordId: item.id,
          operation: 'upsert',
          payload: {
            'id': item.id,
            'plan_id': item.planId,
            'account_id': item.accountId,
            'installment_number': item.installmentNumber,
            'total_installments': item.totalInstallments,
            'amount_kurus': item.amountKurus,
            'statement_month': item.statementMonth.toUtc().toIso8601String(),
            'is_paid': item.isPaid,
            'updated_at': now.toUtc().toIso8601String(),
            'deleted_at': null,
          },
        );
      }
    });
  }

  Stream<List<InstallmentItem>> watchUpcomingInstallments({String? accountId}) {
    final query = select(installmentItems)
      ..where((t) => t.deletedAt.isNull() & t.isPaid.equals(false));
    if (accountId != null) {
      query.where((t) => t.accountId.equals(accountId));
    }
    query.orderBy([
      (t) => OrderingTerm.asc(t.statementMonth),
      (t) => OrderingTerm.asc(t.installmentNumber),
    ]);
    return query.watch();
  }

  // ==================== LOANS ====================

  Stream<List<Loan>> watchActiveLoans() {
    return (select(loans)
          ..where((t) => t.deletedAt.isNull() & t.isClosed.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.firstDueDate)]))
        .watch();
  }

  Future<String> createLoan({
    required String name,
    String? bankName,
    required String loanType,
    required int principalKurus,
    required double monthlyInterestRate,
    required double kkdfRate,
    required double bsmvRate,
    required int termMonths,
    required int monthlyInstallmentKurus,
    required DateTime firstDueDate,
    int paidInstallments = 0,
    int? remainingPrincipalKurus,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now();
    await into(loans).insert(
      LoansCompanion.insert(
        id: id,
        name: name,
        bankName: Value(bankName),
        loanType: Value(loanType),
        principalKurus: principalKurus,
        remainingPrincipalKurus: remainingPrincipalKurus ?? principalKurus,
        monthlyInterestRate: monthlyInterestRate,
        kkdfRate: Value(kkdfRate),
        bsmvRate: Value(bsmvRate),
        termMonths: termMonths,
        paidInstallments: Value(paidInstallments),
        monthlyInstallmentKurus: monthlyInstallmentKurus,
        firstDueDate: firstDueDate,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await enqueueSync(
      tableName: 'loans',
      recordId: id,
      operation: 'upsert',
      payload: {
        'id': id,
        'name': name,
        'bank_name': bankName,
        'loan_type': loanType,
        'principal_kurus': principalKurus,
        'remaining_principal_kurus': remainingPrincipalKurus ?? principalKurus,
        'monthly_interest_rate': monthlyInterestRate,
        'kkdf_rate': kkdfRate,
        'bsmv_rate': bsmvRate,
        'term_months': termMonths,
        'paid_installments': paidInstallments,
        'monthly_installment_kurus': monthlyInstallmentKurus,
        'first_due_date': firstDueDate.toUtc().toIso8601String(),
        'is_closed': false,
        'created_at': now.toUtc().toIso8601String(),
        'updated_at': now.toUtc().toIso8601String(),
      },
    );
    return id;
  }

  Future<void> markLoanInstallmentPaid({
    required Loan loan,
    required int principalPartKurus,
    String? payFromAccountId,
  }) async {
    await transaction(() async {
      final now = DateTime.now();
      final nextPaid = (loan.paidInstallments + 1).clamp(0, loan.termMonths);
      final nextRemaining = (loan.remainingPrincipalKurus - principalPartKurus)
          .clamp(0, loan.principalKurus);
      final isNowClosed = nextPaid >= loan.termMonths || nextRemaining == 0;

      await (update(loans)..where((t) => t.id.equals(loan.id))).write(
        LoansCompanion(
          paidInstallments: Value(nextPaid),
          remainingPrincipalKurus: Value(nextRemaining),
          isClosed: Value(isNowClosed),
          updatedAt: Value(now),
        ),
      );

      if (payFromAccountId != null) {
        await recordTransaction(
          accountId: payFromAccountId,
          type: 'expense',
          amountKurus: loan.monthlyInstallmentKurus,
          occurredAt: now,
          description: '${loan.name} ($nextPaid/${loan.termMonths}. Taksit)',
          categoryId: 'cat_exp_interest',
          isFixed: true,
        );
      }
    });
  }

  // ==================== KMH / EK HESAP ====================

  Stream<List<(Account, KmhProfile)>> watchKmhAccounts() {
    final query = select(accounts).join([
      innerJoin(kmhProfiles, kmhProfiles.accountId.equalsExp(accounts.id)),
    ])..where(accounts.deletedAt.isNull() & accounts.isArchived.equals(false));

    return query.watch().map(
      (rows) => rows
          .map((r) => (r.readTable(accounts), r.readTable(kmhProfiles)))
          .toList(),
    );
  }

  Future<String> createKmhAccount({
    required String name,
    required String bankName,
    required int limitKurus,
    required int initialBalanceKurus,
    required double monthlyInterestRate,
    double kkdfRate = 0.15,
    double bsmvRate = 0.15,
    int statementDay = 1,
  }) async {
    return transaction(() async {
      final accountId = await createAccount(
        name: name,
        type: 'kmh',
        bankName: bankName,
        balanceKurus: initialBalanceKurus,
        colorHex: 0xFFB45309,
      );
      final now = DateTime.now();
      await into(kmhProfiles).insert(
        KmhProfilesCompanion.insert(
          accountId: accountId,
          limitKurus: limitKurus,
          monthlyInterestRate: Value(monthlyInterestRate),
          kkdfRate: Value(kkdfRate),
          bsmvRate: Value(bsmvRate),
          statementDay: Value(statementDay),
          updatedAt: now,
        ),
      );
      await into(kmhEntries).insert(
        KmhEntriesCompanion.insert(
          id: _uuid.v4(),
          accountId: accountId,
          entryDate: now,
          balanceAfterKurus: initialBalanceKurus,
          deltaKurus: initialBalanceKurus,
          note: const Value('Başlangıç bakiyesi'),
          updatedAt: now,
        ),
      );
      return accountId;
    });
  }

  Future<void> recordKmhMovement({
    required String accountId,
    required int deltaKurus,
    required DateTime entryDate,
    String? note,
  }) async {
    await transaction(() async {
      final acc = await (select(
        accounts,
      )..where((t) => t.id.equals(accountId))).getSingle();
      final newBal = acc.balanceKurus + deltaKurus;
      final now = DateTime.now();
      await adjustAccountBalance(accountId, deltaKurus);
      await into(kmhEntries).insert(
        KmhEntriesCompanion.insert(
          id: _uuid.v4(),
          accountId: accountId,
          entryDate: entryDate,
          balanceAfterKurus: newBal,
          deltaKurus: deltaKurus,
          note: Value(note),
          updatedAt: now,
        ),
      );
    });
  }

  Stream<List<KmhEntry>> watchKmhEntries(String accountId) {
    return (select(kmhEntries)
          ..where((t) => t.accountId.equals(accountId) & t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.entryDate)]))
        .watch();
  }

  // ==================== PERSONAL DEBTS ====================

  Stream<List<PersonalDebt>> watchPersonalDebts() {
    return (select(personalDebts)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm.asc(t.isSettled),
            (t) => OrderingTerm.asc(t.dueDate),
          ]))
        .watch();
  }

  Future<String> createPersonalDebt({
    required String personName,
    required String direction,
    required int totalAmountKurus,
    DateTime? dueDate,
    String? note,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now();
    await into(personalDebts).insert(
      PersonalDebtsCompanion.insert(
        id: id,
        personName: personName,
        direction: Value(direction),
        totalAmountKurus: totalAmountKurus,
        dueDate: Value(dueDate),
        note: Value(note),
        createdAt: now,
        updatedAt: now,
      ),
    );
    return id;
  }

  Future<void> addPersonalDebtPayment({
    required PersonalDebt debt,
    required int amountKurus,
    String? note,
  }) async {
    await transaction(() async {
      final now = DateTime.now();
      final nextPaid = (debt.paidAmountKurus + amountKurus).clamp(
        0,
        debt.totalAmountKurus,
      );
      await into(personalDebtPayments).insert(
        PersonalDebtPaymentsCompanion.insert(
          id: _uuid.v4(),
          debtId: debt.id,
          amountKurus: amountKurus,
          paidAt: now,
          note: Value(note),
          updatedAt: now,
        ),
      );
      await (update(personalDebts)..where((t) => t.id.equals(debt.id))).write(
        PersonalDebtsCompanion(
          paidAmountKurus: Value(nextPaid),
          isSettled: Value(nextPaid >= debt.totalAmountKurus),
          updatedAt: Value(now),
        ),
      );
    });
  }

  // ==================== BUDGETS & RECURRING ====================

  Stream<List<Budget>> watchBudgetsForMonth(String yearMonth) {
    return (select(budgets)
          ..where((t) => t.yearMonth.equals(yearMonth) & t.deletedAt.isNull()))
        .watch();
  }

  Stream<List<Budget>> watchEffectiveBudgets(String yearMonth) {
    return (select(budgets)
          ..where(
            (t) =>
                t.deletedAt.isNull() &
                t.yearMonth.isSmallerOrEqualValue(yearMonth),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(t.yearMonth),
            (t) => OrderingTerm.desc(t.updatedAt),
          ]))
        .watch()
        .map((rows) {
          final byCategory = <String, Budget>{};
          for (final row in rows) {
            byCategory.putIfAbsent(row.categoryId, () => row);
          }
          return byCategory.values.toList();
        });
  }

  Future<void> upsertBudget({
    required String categoryId,
    required String yearMonth,
    required int limitKurus,
  }) async {
    final existing =
        await (select(budgets)..where(
              (t) =>
                  t.categoryId.equals(categoryId) &
                  t.yearMonth.equals(yearMonth) &
                  t.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    final now = DateTime.now();
    if (existing != null) {
      await (update(budgets)..where((t) => t.id.equals(existing.id))).write(
        BudgetsCompanion(limitKurus: Value(limitKurus), updatedAt: Value(now)),
      );
    } else {
      await into(budgets).insert(
        BudgetsCompanion.insert(
          id: _uuid.v4(),
          categoryId: categoryId,
          yearMonth: yearMonth,
          limitKurus: limitKurus,
          updatedAt: now,
        ),
      );
    }
  }

  Stream<List<RecurringRule>> watchRecurringRules() {
    return (select(recurringRules)
          ..where((t) => t.deletedAt.isNull() & t.isActive.equals(true))
          ..orderBy([(t) => OrderingTerm.asc(t.dayOfMonth)]))
        .watch();
  }

  Future<String> createRecurringRule({
    required String title,
    String? type,
    required String accountId,
    String? categoryId,
    required int amountKurus,
    required int dayOfMonth,
    bool isFixed = true,
    String? kind,
  }) async {
    final id = _uuid.v4();
    final resolvedKind = kind ?? (type == 'income' ? 'income' : 'bill');
    final resolvedType = resolvedKind == 'income' ? 'income' : 'expense';
    await into(recurringRules).insert(
      RecurringRulesCompanion.insert(
        id: id,
        title: title,
        type: resolvedType,
        kind: Value(resolvedKind),
        accountId: accountId,
        categoryId: Value(categoryId),
        amountKurus: amountKurus,
        dayOfMonth: dayOfMonth.clamp(1, 31),
        isFixed: Value(isFixed),
        updatedAt: DateTime.now(),
      ),
    );
    return id;
  }

  Future<void> updateRecurringRule(
    String id, {
    String? title,
    int? amountKurus,
    int? dayOfMonth,
    String? accountId,
    String? categoryId,
  }) async {
    await (update(recurringRules)..where((t) => t.id.equals(id))).write(
      RecurringRulesCompanion(
        title: title != null ? Value(title) : const Value.absent(),
        amountKurus: amountKurus != null
            ? Value(amountKurus)
            : const Value.absent(),
        dayOfMonth: dayOfMonth != null
            ? Value(dayOfMonth.clamp(1, 31))
            : const Value.absent(),
        accountId: accountId != null ? Value(accountId) : const Value.absent(),
        categoryId: categoryId != null
            ? Value(categoryId)
            : const Value.absent(),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> cancelRecurringRule(String id) async {
    final now = DateTime.now();
    await (update(recurringRules)..where((t) => t.id.equals(id))).write(
      RecurringRulesCompanion(
        isActive: const Value(false),
        cancelledAt: Value(now),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> restoreRecurringRule(String id) async {
    await (update(recurringRules)..where((t) => t.id.equals(id))).write(
      RecurringRulesCompanion(
        isActive: const Value(true),
        cancelledAt: const Value(null),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  // ==================== MERCHANT RULES ====================

  Stream<List<MerchantRule>> watchMerchantRules() {
    return (select(merchantRules)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .watch();
  }

  Future<String> createMerchantRule({
    required String pattern,
    required String categoryId,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now();
    final trimmed = pattern.trim();
    await into(merchantRules).insert(
      MerchantRulesCompanion.insert(
        id: id,
        pattern: trimmed,
        categoryId: categoryId,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await enqueueSync(
      tableName: 'merchant_rules',
      recordId: id,
      operation: 'upsert',
      payload: {
        'id': id,
        'pattern': trimmed,
        'category_id': categoryId,
        'created_at': now.toUtc().toIso8601String(),
        'updated_at': now.toUtc().toIso8601String(),
      },
    );
    return id;
  }

  Future<int> applyDueRecurringRulesForMonth(int year, int month) async {
    final ym = '$year-${month.toString().padLeft(2, '0')}';
    final rules = await (select(
      recurringRules,
    )..where((t) => t.deletedAt.isNull() & t.isActive.equals(true))).get();

    var appliedCount = 0;
    for (final rule in rules) {
      if (rule.lastExecutedMonth == ym) continue;
      final execDate = CreditCardEngine.clampDayOfMonth(
        year,
        month,
        rule.dayOfMonth,
      );
      await recordTransaction(
        accountId: rule.accountId,
        type: rule.type,
        amountKurus: rule.amountKurus,
        occurredAt: execDate,
        description: '${rule.title} (Otomatik)',
        categoryId: rule.categoryId,
        isFixed: rule.isFixed,
      );
      await (update(recurringRules)..where((t) => t.id.equals(rule.id))).write(
        RecurringRulesCompanion(
          lastExecutedMonth: Value(ym),
          updatedAt: Value(DateTime.now()),
        ),
      );
      appliedCount++;
    }
    return appliedCount;
  }

  // ==================== SAVINGS & ASSETS ====================

  Stream<List<SavingsGoal>> watchSavingsGoals() {
    return (select(savingsGoals)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm.asc(t.isCompleted),
            (t) => OrderingTerm.asc(t.createdAt),
          ]))
        .watch();
  }

  Future<String> createSavingsGoal({
    required String name,
    required int targetAmountKurus,
    int currentAmountKurus = 0,
    int monthlyContributionKurus = 0,
    DateTime? targetDate,
    int colorHex = 0xFF059669,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now();
    await into(savingsGoals).insert(
      SavingsGoalsCompanion.insert(
        id: id,
        name: name,
        targetAmountKurus: targetAmountKurus,
        currentAmountKurus: Value(currentAmountKurus),
        monthlyContributionKurus: Value(monthlyContributionKurus),
        targetDate: Value(targetDate),
        colorHex: Value(colorHex),
        isCompleted: Value(currentAmountKurus >= targetAmountKurus),
        createdAt: now,
        updatedAt: now,
      ),
    );
    return id;
  }

  Future<void> addSavingsContribution({
    required SavingsGoal goal,
    required int amountKurus,
  }) async {
    final nextAmount = goal.currentAmountKurus + amountKurus;
    await (update(savingsGoals)..where((t) => t.id.equals(goal.id))).write(
      SavingsGoalsCompanion(
        currentAmountKurus: Value(nextAmount),
        isCompleted: Value(nextAmount >= goal.targetAmountKurus),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Stream<List<AssetHolding>> watchAssetHoldings() {
    return (select(assetHoldings)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .watch();
  }

  Future<String> createAssetHolding({
    required String name,
    required String assetType,
    required String currency,
    required double quantity,
    required int unitPriceTryKurus,
    double? annualGrossRate,
    double? withholdingTaxRate,
    DateTime? maturityDate,
  }) async {
    final id = _uuid.v4();
    await into(assetHoldings).insert(
      AssetHoldingsCompanion.insert(
        id: id,
        name: name,
        assetType: assetType,
        currency: Value(currency),
        quantity: Value(quantity),
        unitPriceTryKurus: unitPriceTryKurus,
        annualGrossRate: Value(annualGrossRate),
        withholdingTaxRate: Value(withholdingTaxRate),
        maturityDate: Value(maturityDate),
        updatedAt: DateTime.now(),
      ),
    );
    return id;
  }

  Future<void> updateAssetUnitPrice(String id, int newUnitPriceTryKurus) async {
    await (update(assetHoldings)..where((t) => t.id.equals(id))).write(
      AssetHoldingsCompanion(
        unitPriceTryKurus: Value(newUnitPriceTryKurus),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  // ==================== SAVINGS MOVES ====================

  Future<String> setAside({
    required String goalId,
    required int amountKurus,
    DateTime? at,
  }) async {
    if (amountKurus <= 0) {
      throw ArgumentError.value(
        amountKurus,
        'amountKurus',
        'Ayrılacak tutar pozitif olmalıdır.',
      );
    }
    return transaction(() async {
      final now = DateTime.now();
      final moveAt = at ?? now;

      final goal = await (select(
        savingsGoals,
      )..where((t) => t.id.equals(goalId))).getSingleOrNull();

      if (goal == null) {
        if (goalId != 'goal_emergency') {
          throw StateError('Birikim hedefi bulunamadı: $goalId');
        }
        await into(savingsGoals).insert(
          SavingsGoalsCompanion.insert(
            id: 'goal_emergency',
            name: 'Acil fon',
            targetAmountKurus: 0,
            currentAmountKurus: Value(amountKurus),
            colorHex: const Value(0xFF0B8BD1),
            isCompleted: const Value(false),
            createdAt: now,
            updatedAt: now,
          ),
        );
      } else if (goal.deletedAt != null) {
        if (goalId != 'goal_emergency') {
          throw StateError('Birikim hedefi bulunamadı: $goalId');
        }
        await (update(
          savingsGoals,
        )..where((t) => t.id.equals(goalId))).write(
          SavingsGoalsCompanion(
            currentAmountKurus: Value(amountKurus),
            isCompleted: const Value(false),
            deletedAt: const Value(null),
            updatedAt: Value(now),
          ),
        );
      } else {
        final nextAmount = goal.currentAmountKurus + amountKurus;
        final isCompleted =
            goal.targetAmountKurus > 0 && nextAmount >= goal.targetAmountKurus;
        await (update(
          savingsGoals,
        )..where((t) => t.id.equals(goalId))).write(
          SavingsGoalsCompanion(
            currentAmountKurus: Value(nextAmount),
            isCompleted: Value(isCompleted),
            updatedAt: Value(now),
          ),
        );
      }

      final moveId = _uuid.v4();
      await into(savingsMoves).insert(
        SavingsMovesCompanion.insert(
          id: moveId,
          goalId: goalId,
          amountKurus: amountKurus,
          at: moveAt,
          createdAt: now,
          updatedAt: now,
        ),
      );

      await enqueueSync(
        tableName: 'savings_moves',
        recordId: moveId,
        operation: 'upsert',
        payload: {
          'id': moveId,
          'goal_id': goalId,
          'amount_kurus': amountKurus,
          'at': moveAt.toUtc().toIso8601String(),
          'created_at': now.toUtc().toIso8601String(),
          'updated_at': now.toUtc().toIso8601String(),
        },
      );

      return moveId;
    });
  }

  Future<void> undoSetAside(String moveId) async {
    await transaction(() async {
      final move = await (select(
        savingsMoves,
      )..where((t) => t.id.equals(moveId))).getSingleOrNull();
      if (move == null || move.deletedAt != null) return;

      final now = DateTime.now();
      await (update(savingsMoves)..where((t) => t.id.equals(moveId))).write(
        SavingsMovesCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );

      final goal = await (select(
        savingsGoals,
      )..where((t) => t.id.equals(move.goalId))).getSingleOrNull();
      if (goal != null) {
        final rawNext = goal.currentAmountKurus - move.amountKurus;
        final nextAmount = rawNext < 0 ? 0 : rawNext;
        final isCompleted =
            goal.targetAmountKurus > 0 && nextAmount >= goal.targetAmountKurus;
        await (update(
          savingsGoals,
        )..where((t) => t.id.equals(goal.id))).write(
          SavingsGoalsCompanion(
            currentAmountKurus: Value(nextAmount),
            isCompleted: Value(isCompleted),
            updatedAt: Value(now),
          ),
        );
      }

      await enqueueSync(
        tableName: 'savings_moves',
        recordId: moveId,
        operation: 'delete',
        payload: {
          'id': moveId,
          'deleted_at': now.toUtc().toIso8601String(),
          'updated_at': now.toUtc().toIso8601String(),
        },
      );
    });
  }

  Stream<List<SavingsMove>> watchSavingsMovesForMonth(DateTime month) {
    final start = DateTime(month.year, month.month, 1);
    final end = DateTime(month.year, month.month + 1, 1);
    return (select(savingsMoves)
          ..where(
            (t) =>
                t.deletedAt.isNull() &
                t.at.isBiggerOrEqualValue(start) &
                t.at.isSmallerThanValue(end),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.at)]))
        .watch();
  }

  // ==================== PURCHASE QUEUE ====================

  Future<String> addToQueue({
    required String name,
    required int amountKurus,
    DateTime? at,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Ürün adı boş olamaz.');
    }
    if (amountKurus <= 0) {
      throw ArgumentError.value(
        amountKurus,
        'amountKurus',
        'Tutar pozitif olmalıdır.',
      );
    }
    final id = _uuid.v4();
    final now = DateTime.now();
    final addedAt = at ?? now;
    await into(purchaseQueue).insert(
      PurchaseQueueCompanion.insert(
        id: id,
        name: trimmed,
        amountKurus: amountKurus,
        addedAt: addedAt,
        updatedAt: now,
      ),
    );
    await enqueueSync(
      tableName: 'purchase_queue',
      recordId: id,
      operation: 'upsert',
      payload: {
        'id': id,
        'name': trimmed,
        'amount_kurus': amountKurus,
        'added_at': addedAt.toUtc().toIso8601String(),
        'updated_at': now.toUtc().toIso8601String(),
      },
    );
    return id;
  }

  static DateTime _addCalendarDays(DateTime date, int days) {
    if (date.isUtc) {
      return DateTime.utc(
        date.year,
        date.month,
        date.day + days,
        date.hour,
        date.minute,
        date.second,
        date.millisecond,
        date.microsecond,
      );
    }
    return DateTime(
      date.year,
      date.month,
      date.day + days,
      date.hour,
      date.minute,
      date.second,
      date.millisecond,
      date.microsecond,
    );
  }

  Future<void> postponeQueueItem(String id, {DateTime? now}) async {
    await transaction(() async {
      final item = await (select(
        purchaseQueue,
      )..where((t) => t.id.equals(id))).getSingleOrNull();
      if (item == null || item.deletedAt != null) return;

      final refNow = now ?? DateTime.now();
      final until = _addCalendarDays(refNow, 30);
      await (update(purchaseQueue)..where((t) => t.id.equals(id))).write(
        PurchaseQueueCompanion(
          postponedUntil: Value(until),
          updatedAt: Value(refNow),
        ),
      );
      await enqueueSync(
        tableName: 'purchase_queue',
        recordId: id,
        operation: 'upsert',
        payload: {
          'id': item.id,
          'name': item.name,
          'amount_kurus': item.amountKurus,
          'added_at': item.addedAt.toUtc().toIso8601String(),
          'postponed_until': until.toUtc().toIso8601String(),
          'decision': item.decision,
          'decided_at': item.decidedAt?.toUtc().toIso8601String(),
          'updated_at': refNow.toUtc().toIso8601String(),
        },
      );
    });
  }

  Future<void> decideQueueItem(
    String id,
    String decision, {
    DateTime? now,
  }) async {
    if (decision != 'bought' && decision != 'dropped') {
      throw ArgumentError.value(
        decision,
        'decision',
        "Karar 'bought' veya 'dropped' olmalıdır.",
      );
    }
    await transaction(() async {
      final item = await (select(
        purchaseQueue,
      )..where((t) => t.id.equals(id))).getSingleOrNull();
      if (item == null || item.deletedAt != null) return;

      final refNow = now ?? DateTime.now();
      await (update(purchaseQueue)..where((t) => t.id.equals(id))).write(
        PurchaseQueueCompanion(
          decision: Value(decision),
          decidedAt: Value(refNow),
          updatedAt: Value(refNow),
        ),
      );
      await enqueueSync(
        tableName: 'purchase_queue',
        recordId: id,
        operation: 'upsert',
        payload: {
          'id': item.id,
          'name': item.name,
          'amount_kurus': item.amountKurus,
          'added_at': item.addedAt.toUtc().toIso8601String(),
          'postponed_until': item.postponedUntil?.toUtc().toIso8601String(),
          'decision': decision,
          'decided_at': refNow.toUtc().toIso8601String(),
          'updated_at': refNow.toUtc().toIso8601String(),
        },
      );
    });
  }

  Stream<List<PurchaseQueueData>> watchQueue() {
    return (select(purchaseQueue)
          ..where((t) => t.deletedAt.isNull() & t.decision.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.addedAt)]))
        .watch();
  }

  Stream<List<PurchaseQueueData>> watchDroppedQueue() {
    return (select(purchaseQueue)
          ..where((t) => t.deletedAt.isNull() & t.decision.equals('dropped'))
          ..orderBy([
            (t) => OrderingTerm.desc(t.decidedAt),
            (t) => OrderingTerm.desc(t.addedAt),
          ]))
        .watch();
  }

  // ==================== SETTINGS ====================

  Stream<String?> watchSetting(String key) {
    return (select(appSettings)..where((t) => t.key.equals(key)))
        .watchSingleOrNull()
        .map((row) => row?.value);
  }

  Future<void> putSetting(String key, String value) async {
    await into(appSettings).insertOnConflictUpdate(
      AppSettingsCompanion.insert(
        key: key,
        value: value,
        updatedAt: DateTime.now(),
      ),
    );
  }
}
