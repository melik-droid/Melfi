import 'dart:convert';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/database/app_database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  group('recurring rules', () {
    test(
      'kind derives type correctly for subscription, bill, and income',
      () async {
        final subId = await db.createRecurringRule(
          title: 'Claude',
          accountId: 'acc_isbank_checking',
          amountKurus: 100000,
          dayOfMonth: 5,
          kind: 'subscription',
        );
        final incId = await db.createRecurringRule(
          title: 'Maaş',
          accountId: 'acc_isbank_checking',
          amountKurus: 1200000,
          dayOfMonth: 15,
          kind: 'income',
        );
        final billId = await db.createRecurringRule(
          title: 'Elektrik',
          accountId: 'acc_isbank_checking',
          amountKurus: 45000,
          dayOfMonth: 10,
        );

        final rules = await db.watchRecurringRules().first;
        final byId = {for (final r in rules) r.id: r};

        expect(byId[subId]!.type, 'expense');
        expect(byId[subId]!.kind, 'subscription');
        expect(byId[subId]!.cancelledAt, isNull);

        expect(byId[incId]!.type, 'income');
        expect(byId[incId]!.kind, 'income');

        expect(byId[billId]!.type, 'expense');
        expect(byId[billId]!.kind, 'bill');
      },
    );

    test('updateRecurringRule updates provided fields only', () async {
      final id = await db.createRecurringRule(
        title: 'İnternet',
        accountId: 'acc_isbank_checking',
        categoryId: 'cat_exp_bills',
        amountKurus: 40000,
        dayOfMonth: 10,
        kind: 'bill',
      );

      await db.updateRecurringRule(
        id,
        title: 'Fiber İnternet',
        amountKurus: 55000,
        dayOfMonth: 12,
      );

      final updated = await (db.select(
        db.recurringRules,
      )..where((t) => t.id.equals(id))).getSingle();
      expect(updated.title, 'Fiber İnternet');
      expect(updated.amountKurus, 55000);
      expect(updated.dayOfMonth, 12);
      expect(updated.accountId, 'acc_isbank_checking');
      expect(updated.categoryId, 'cat_exp_bills');
      expect(updated.kind, 'bill');
    });

    test('cancelRecurringRule and restoreRecurringRule round-trip isActive and cancelledAt', () async {
      final id = await db.createRecurringRule(
        title: 'HBO Max',
        accountId: 'acc_isbank_checking',
        amountKurus: 11500,
        dayOfMonth: 28,
        kind: 'subscription',
      );

      await db.cancelRecurringRule(id);

      final cancelled = await (db.select(
        db.recurringRules,
      )..where((t) => t.id.equals(id))).getSingle();
      expect(cancelled.isActive, isFalse);
      expect(cancelled.cancelledAt, isNotNull);
      expect(await db.watchRecurringRules().first, isEmpty);

      await db.restoreRecurringRule(id);

      final restored = await (db.select(
        db.recurringRules,
      )..where((t) => t.id.equals(id))).getSingle();
      expect(restored.isActive, isTrue);
      expect(restored.cancelledAt, isNull);
      expect(await db.watchRecurringRules().first, hasLength(1));
    });
  });

  group('effective budgets', () {
    test(
      'carries forward latest budget on or before requested month',
      () async {
        await db.upsertBudget(
          categoryId: 'cat_exp_market',
          yearMonth: '2026-09',
          limitKurus: 100000,
        );
        await db.upsertBudget(
          categoryId: 'cat_exp_market',
          yearMonth: '2026-11',
          limitKurus: 150000,
        );

        final oct = await db.watchEffectiveBudgets('2026-10').first;
        expect(oct, hasLength(1));
        expect(oct.single.limitKurus, 100000);

        final dec = await db.watchEffectiveBudgets('2026-12').first;
        expect(dec, hasLength(1));
        expect(dec.single.limitKurus, 150000);

        final aug = await db.watchEffectiveBudgets('2026-08').first;
        expect(aug, isEmpty);
      },
    );
  });

  group('review inbox', () {
    test('recordTransaction with needsReview appears in inbox and confirmReview clears it', () async {
      final txId = await db.recordTransaction(
        accountId: 'acc_cash_try',
        type: 'expense',
        amountKurus: 45000,
        occurredAt: DateTime(2026, 11, 20),
        description: 'MIGROS SANAL',
        categoryId: 'cat_exp_other',
        needsReview: true,
      );

      final inbox = await db.watchReviewInbox().first;
      expect(inbox, hasLength(1));
      expect(inbox.single.id, txId);
      expect(inbox.single.needsReview, isTrue);
      expect(await db.watchReviewCount().first, 1);

      await db.confirmReview(txId, categoryId: 'cat_exp_market');

      expect(await db.watchReviewInbox().first, isEmpty);
      expect(await db.watchReviewCount().first, 0);

      final confirmed = await (db.select(
        db.transactions,
      )..where((t) => t.id.equals(txId))).getSingle();
      expect(confirmed.needsReview, isFalse);
      expect(confirmed.categoryId, 'cat_exp_market');

      final syncItems = await (db.select(
        db.syncOutbox,
      )..where((t) => t.tableNameCol.equals('transactions'))).get();
      expect(syncItems, hasLength(2));
      final firstPayload =
          jsonDecode(syncItems.first.payloadJson) as Map<String, dynamic>;
      final lastPayload =
          jsonDecode(syncItems.last.payloadJson) as Map<String, dynamic>;
      expect(firstPayload['needs_review'], isTrue);
      expect(lastPayload['needs_review'], isFalse);
      expect(lastPayload['category_id'], 'cat_exp_market');
    });

    test(
      'setTransactionsNeedReview marks existing transactions for review',
      () async {
        final txId = await db.recordTransaction(
          accountId: 'acc_cash_try',
          type: 'expense',
          amountKurus: 12000,
          occurredAt: DateTime(2026, 11, 21),
          description: 'A101',
        );
        expect(await db.watchReviewCount().first, 0);

        await db.setTransactionsNeedReview([txId]);

        final inbox = await db.watchReviewInbox().first;
        expect(inbox, hasLength(1));
        expect(inbox.single.id, txId);
        expect(await db.watchReviewCount().first, 1);
      },
    );
  });

  group('merchant rules', () {
    test(
      'createMerchantRule trims pattern and streams via watchMerchantRules',
      () async {
        final ruleId = await db.createMerchantRule(
          pattern: '  MIGROS  ',
          categoryId: 'cat_exp_market',
        );

        final rules = await db.watchMerchantRules().first;
        expect(rules, hasLength(1));
        expect(rules.single.id, ruleId);
        expect(rules.single.pattern, 'MIGROS');
        expect(rules.single.categoryId, 'cat_exp_market');

        final syncItems = await (db.select(
          db.syncOutbox,
        )..where((t) => t.tableNameCol.equals('merchant_rules'))).get();
        expect(syncItems, hasLength(1));
        final payload =
            jsonDecode(syncItems.single.payloadJson) as Map<String, dynamic>;
        expect(payload['pattern'], 'MIGROS');
        expect(payload['category_id'], 'cat_exp_market');
      },
    );
  });
}
