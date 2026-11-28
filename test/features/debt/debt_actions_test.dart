import 'dart:async';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/database/app_database.dart';
import 'package:melfi/core/database/database_provider.dart';
import 'package:melfi/features/debt/debt_actions.dart';
import 'package:melfi/features/home/home_providers.dart';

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

  Future<T> waitForData<T>(
    ProviderContainer container,
    ProviderListenable<AsyncValue<T>> provider, {
    bool Function(T)? where,
  }) async {
    final completer = Completer<T>();
    final sub = container.listen(provider, (_, next) {
      if (completer.isCompleted) return;
      if (next.hasValue) {
        final value = next.requireValue;
        if (where == null || where(value)) {
          completer.complete(value);
        }
      } else if (next.hasError) {
        completer.completeError(next.error!, next.stackTrace);
      }
    }, fireImmediately: true);
    addTearDown(sub.close);
    return completer.future.timeout(const Duration(seconds: 2));
  }

  group('card payments and creation', () {
    test('payCard and undoCardPayment update and restore both balances', () async {
      final checkingId = await db.createAccount(
        name: 'Vadesiz',
        type: 'checking',
        bankName: 'İş Bankası',
        balanceKurus: 2000000,
      );
      final cardId = await db.createCreditCard(
        name: 'İş Bankası',
        bankName: 'İş Bankası',
        creditLimitKurus: 31210000,
        currentDebtKurus: 4252528,
        closingDay: 10,
        dueDay: 20,
        minPaymentRate: 0.40,
        contractualMonthlyRate: 0.045,
        overdueMonthlyRate: 0.048,
      );

      final txId = await payCard(
        db,
        fromAccountId: checkingId,
        cardAccountId: cardId,
        amountKurus: 1701011,
      );

      expect((await accountById(checkingId)).balanceKurus, 298989);
      expect((await accountById(cardId)).balanceKurus, -2551517);

      final tx = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(txId))).getSingle();
      expect(tx.type, 'card_payment');
      expect(tx.accountId, checkingId);
      expect(tx.counterpartyAccountId, cardId);
      expect(tx.amountKurus, 1701011);

      await undoCardPayment(db, txId);

      expect((await accountById(checkingId)).balanceKurus, 2000000);
      expect((await accountById(cardId)).balanceKurus, -4252528);
    });

    test('Özet to-do disappears after payCard and returns after undo', () async {
      final fixedToday = DateTime(2026, 11, 12);
      final checkingId = await db.createAccount(
        name: 'Vadesiz',
        type: 'checking',
        bankName: 'İş Bankası',
        balanceKurus: 2000000,
      );
      await db.createRecurringRule(
        title: 'Maaş',
        type: 'income',
        accountId: checkingId,
        amountKurus: 1200000,
        dayOfMonth: 15,
      );
      final cardId = await db.createCreditCard(
        name: 'İş Bankası',
        bankName: 'İş Bankası',
        creditLimitKurus: 31210000,
        currentDebtKurus: 4252528,
        closingDay: 10,
        dueDay: 20,
        minPaymentRate: 0.40,
        contractualMonthlyRate: 0.045,
        overdueMonthlyRate: 0.048,
      );

      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          todayProvider.overrideWithValue(fixedToday),
        ],
      );
      addTearDown(container.dispose);

      bool isCardTodo(String title) => title.contains('asgari ödemesi');

      final initialTodos = await waitForData(
        container,
        todosProvider,
        where: (items) => items.any((t) => isCardTodo(t.title)),
      );
      expect(
        initialTodos.where((t) => isCardTodo(t.title)).single.amountKurus,
        1701011,
      );

      final txId = await payCard(
        db,
        fromAccountId: checkingId,
        cardAccountId: cardId,
        amountKurus: 1701011,
        at: fixedToday,
      );

      final afterPayTodos = await waitForData(
        container,
        todosProvider,
        where: (items) => !items.any((t) => isCardTodo(t.title)),
      );
      expect(afterPayTodos.where((t) => isCardTodo(t.title)), isEmpty);

      await undoCardPayment(db, txId);

      final afterUndoTodos = await waitForData(
        container,
        todosProvider,
        where: (items) => items.any((t) => isCardTodo(t.title)),
      );
      expect(
        afterUndoTodos.where((t) => isCardTodo(t.title)).single.amountKurus,
        1701011,
      );
    });

    test('createCreditCard stores valid last4 and rejects invalid last4', () async {
      final cardId = await db.createCreditCard(
        name: 'Maximum',
        bankName: 'İş Bankası',
        creditLimitKurus: 31210000,
        currentDebtKurus: 4252528,
        closingDay: 10,
        dueDay: 20,
        minPaymentRate: 0.40,
        contractualMonthlyRate: 0.045,
        overdueMonthlyRate: 0.048,
        last4: '4821',
      );

      final cards = await db.watchCreditCards().first;
      final (_, profile) = cards.singleWhere((pair) => pair.$1.id == cardId);
      expect(profile.last4, '4821');

      await expectLater(
        () => db.createCreditCard(
          name: 'Hatalı',
          bankName: 'Banka',
          creditLimitKurus: 1000000,
          currentDebtKurus: 0,
          closingDay: 10,
          dueDay: 20,
          minPaymentRate: 0.20,
          contractualMonthlyRate: 0.045,
          overdueMonthlyRate: 0.048,
          last4: '48a1',
        ),
        throwsA(isA<ArgumentError>()),
      );

      await expectLater(
        () => db.createCreditCard(
          name: 'Kısa',
          bankName: 'Banka',
          creditLimitKurus: 1000000,
          currentDebtKurus: 0,
          closingDay: 10,
          dueDay: 20,
          minPaymentRate: 0.20,
          contractualMonthlyRate: 0.045,
          overdueMonthlyRate: 0.048,
          last4: '482',
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('updateCreditCard updates fields and validates last4', () async {
      final cardId = await db.createCreditCard(
        name: 'İş Bankası',
        bankName: 'İş Bankası',
        creditLimitKurus: 31210000,
        currentDebtKurus: 4252528,
        closingDay: 10,
        dueDay: 20,
        minPaymentRate: 0.40,
        contractualMonthlyRate: 0.045,
        overdueMonthlyRate: 0.048,
      );

      await db.updateCreditCard(
        cardId,
        name: 'Maximum',
        bankName: 'Türkiye İş Bankası',
        colorHex: 0xFF0E0E12,
        last4: '9012',
        creditLimitKurus: 40000000,
        closingDay: 15,
        dueDay: 25,
      );

      final cards = await db.watchCreditCards().first;
      final (account, profile) = cards.singleWhere((p) => p.$1.id == cardId);
      expect(account.name, 'Maximum');
      expect(account.bankName, 'Türkiye İş Bankası');
      expect(account.colorHex, 0xFF0E0E12);
      expect(profile.last4, '9012');
      expect(profile.creditLimitKurus, 40000000);
      expect(profile.closingDay, 15);
      expect(profile.dueDay, 25);

      await expectLater(
        () => db.updateCreditCard(cardId, last4: '48a1'),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}
