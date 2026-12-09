import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../db/providers.dart';
import '../db/tables.dart';
import 'wallet_settings.dart';

/// Bank accounts and cash.
class AccountsRepo {
  AccountsRepo(this.db);

  final AppDatabase db;

  SimpleSelectStatement<$AccountsTable, Account> _byId(String id) =>
      db.select(db.accounts)..where((a) => a.id.equals(id));

  Future<void> _write(String id, AccountsCompanion values) =>
      (db.update(db.accounts)..where((a) => a.id.equals(id))).write(
        values.copyWith(updatedAt: Value(db.now())),
      );

  /// Accounts that are neither archived nor deleted.
  Stream<List<Account>> watchActive() => (db.select(
    db.accounts,
  )..where((a) => a.deletedAt.isNull() & a.archivedAt.isNull())).watch();

  /// A new bank account whose balance is [balanceKurus] right now.
  Future<String> add({
    required String name,
    String? bankName,
    required int balanceKurus,
    int? overdraftLimitKurus,
  }) async {
    final id = newId();
    final now = db.now();
    await db
        .into(db.accounts)
        .insert(
          AccountsCompanion.insert(
            id: Value(id),
            name: name,
            kind: 'bank',
            bankName: Value(bankName),
            openingBalanceKurus: balanceKurus,
            openingAt: now,
            overdraftLimitKurus: Value(overdraftLimitKurus),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  Future<void> update(
    String id, {
    required String name,
    String? bankName,
    int? overdraftLimitKurus,
  }) => _write(
    id,
    AccountsCompanion(
      name: Value(name),
      bankName: Value(bankName),
      overdraftLimitKurus: Value(overdraftLimitKurus),
    ),
  );

  /// "Bakiyeyi düzelt": the balance is [balanceKurus] as of now.
  Future<void> correctBalance(String id, int balanceKurus) => _write(
    id,
    AccountsCompanion(
      openingBalanceKurus: Value(balanceKurus),
      openingAt: Value(db.now()),
    ),
  );

  /// Archives the account. If it was the default payment, cash becomes the
  /// default and the old stored value is returned for [restore].
  Future<String?> archive(String id) => db.transaction(() async {
    final row = await _byId(id).getSingle();
    if (row.kind == 'cash') {
      throw StateError('The cash account cannot be archived.');
    }
    await _write(id, AccountsCompanion(archivedAt: Value(db.now())));
    return releaseDefault(db, PaymentRef(PaymentKind.account, id));
  });

  /// Puts back [snapshot] as it was (undo), and the default payment if given.
  Future<void> restore(Account snapshot, {String? defaultPayment}) =>
      db.transaction(() async {
        await db
            .update(db.accounts)
            .replace(snapshot.copyWith(updatedAt: db.now()));
        if (defaultPayment != null) {
          await db.setSetting(defaultPaymentKey, defaultPayment);
        }
      });

  /// Soft delete; used to undo an add.
  Future<void> remove(String id) =>
      _write(id, AccountsCompanion(deletedAt: Value(db.now())));
}

final accountsRepoProvider = Provider<AccountsRepo>(
  (ref) => AccountsRepo(ref.watch(databaseProvider)),
);
