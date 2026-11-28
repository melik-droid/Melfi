import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/database/app_database.dart';
import 'package:melfi/features/money/logic/calendar_marks.dart';
import 'package:melfi/features/money/logic/category_guess.dart';
import 'package:melfi/features/money/logic/moves.dart';
import 'package:melfi/features/money/logic/subscription_cost.dart';

void main() {
  final stamp = DateTime(2026, 11, 1);

  Transaction tx({
    required String id,
    String accountId = 'acc_cash',
    String? categoryId = 'cat_exp_market',
    required String type,
    required int amountKurus,
    required DateTime occurredAt,
    String description = 'İşlem',
    DateTime? deletedAt,
  }) {
    return Transaction(
      id: id,
      accountId: accountId,
      categoryId: categoryId,
      type: type,
      amountKurus: amountKurus,
      occurredAt: occurredAt,
      description: description,
      isFixed: false,
      needsReview: false,
      createdAt: stamp,
      updatedAt: stamp,
      deletedAt: deletedAt,
    );
  }

  MerchantRule merchantRule({
    required String id,
    required String pattern,
    required String categoryId,
    DateTime? deletedAt,
  }) {
    return MerchantRule(
      id: id,
      pattern: pattern,
      categoryId: categoryId,
      createdAt: stamp,
      updatedAt: stamp,
      deletedAt: deletedAt,
    );
  }

  RecurringRule recurringRule({
    required String id,
    required String title,
    required String kind,
    required int amountKurus,
    int dayOfMonth = 15,
    bool isActive = true,
    DateTime? cancelledAt,
    DateTime? deletedAt,
  }) {
    return RecurringRule(
      id: id,
      title: title,
      type: kind == 'income' ? 'income' : 'expense',
      kind: kind,
      accountId: 'acc_checking',
      amountKurus: amountKurus,
      dayOfMonth: dayOfMonth,
      isFixed: true,
      isActive: isActive,
      cancelledAt: cancelledAt,
      updatedAt: stamp,
      deletedAt: deletedAt,
    );
  }

  (Account, CreditCardProfile) cardPair({
    String id = 'card_is',
    String name = 'İş Bankası',
    int balanceKurus = -4252528,
    int closingDay = 10,
    int dueDay = 20,
    double minPaymentRate = 0.40,
    bool isArchived = false,
    DateTime? deletedAt,
  }) {
    final account = Account(
      id: id,
      name: name,
      type: 'credit_card',
      bankName: name,
      currency: 'TRY',
      balanceKurus: balanceKurus,
      colorHex: 0xFF1E3A8A,
      isArchived: isArchived,
      createdAt: stamp,
      updatedAt: stamp,
      deletedAt: deletedAt,
    );
    final profile = CreditCardProfile(
      accountId: id,
      creditLimitKurus: 31210000,
      closingDay: closingDay,
      dueDay: dueDay,
      minPaymentRate: minPaymentRate,
      contractualMonthlyRate: 0.045,
      overdueMonthlyRate: 0.048,
      kkdfRate: 0.15,
      bsmvRate: 0.15,
      updatedAt: stamp,
    );
    return (account, profile);
  }

  group('foldTr', () {
    test('folds dotted and dotless Turkish I consistently', () {
      expect(foldTr('MİGROS SANAL'), contains('migros'));
      expect(foldTr('Migros Jet'), contains('migros'));
      expect(foldTr('MIGROS'), contains('migros'));
      expect(foldTr('MİGROS'), 'migros');
      expect(foldTr('Migros'), 'migros');
      expect(foldTr('MIGROS'), 'migros');
      expect(foldTr('MI\u0307GROS'), 'migros');
      expect(foldTr('IŞIK'), 'işik');
    });
  });

  group('category guess & rule pattern', () {
    test('matches rule with Turkish folding over importer suggestion', () {
      final rules = [
        merchantRule(
          id: 'r1',
          pattern: 'migros',
          categoryId: 'cat_exp_market',
        ),
      ];

      expect(
        guessCategory(
          'MİGROS SANAL',
          rules,
          importerSuggestion: 'cat_exp_other',
        ),
        'cat_exp_market',
      );
      expect(
        guessCategory(
          'Migros Jet',
          rules,
          importerSuggestion: 'cat_exp_other',
        ),
        'cat_exp_market',
      );
      expect(
        guessCategory('MIGROS', rules, importerSuggestion: 'cat_exp_other'),
        'cat_exp_market',
      );
    });

    test('falls back to importerSuggestion when no rule matches', () {
      expect(
        guessCategory(
          'BİLİNMEYEN İŞYERİ',
          const [],
          importerSuggestion: 'cat_exp_other',
        ),
        'cat_exp_other',
      );
      expect(guessCategory('BİLİNMEYEN İŞYERİ', const []), isNull);
    });

    test('longest matching pattern wins', () {
      final rules = [
        merchantRule(id: 'r1', pattern: 'a101', categoryId: 'market'),
        merchantRule(id: 'r2', pattern: 'a101 kart', categoryId: 'bills'),
      ];

      expect(guessCategory('A101 KART ODEME', rules), 'bills');
      expect(guessCategory('A101 KART ODEME', rules.reversed.toList()), 'bills');
    });

    test('ignores deleted rules', () {
      final rules = [
        merchantRule(
          id: 'r1',
          pattern: 'migros',
          categoryId: 'cat_exp_market',
          deletedAt: stamp,
        ),
      ];

      expect(
        guessCategory(
          'MİGROS SANAL',
          rules,
          importerSuggestion: 'cat_exp_other',
        ),
        'cat_exp_other',
      );
    });

    test('suggestRulePattern extracts first word letters only', () {
      expect(suggestRulePattern('MIGROS SANAL MAGAZA'), 'MIGROS');
      expect(suggestRulePattern('  ŞOK MARKET 123'), 'ŞOK');
      expect(suggestRulePattern('1234 MIGROS/ANKARA'), 'MIGROS');
      expect(suggestRulePattern('12345'), '');
    });
  });

  group('groupMoves', () {
    test('groups transactions by day newest first with signed day totals', () {
      final txs = [
        tx(
          id: 't1',
          type: 'expense',
          amountKurus: 45000,
          occurredAt: DateTime(2026, 11, 20, 10, 0),
          description: 'Migros',
        ),
        tx(
          id: 't2',
          type: 'income',
          amountKurus: 100000,
          occurredAt: DateTime(2026, 11, 20, 14, 0),
          description: 'İade',
        ),
        tx(
          id: 't3',
          type: 'expense',
          amountKurus: 20000,
          occurredAt: DateTime(2026, 11, 22, 9, 0),
          description: 'Kahve',
        ),
        // Different month should be excluded.
        tx(
          id: 't4',
          type: 'expense',
          amountKurus: 50000,
          occurredAt: DateTime(2026, 10, 22, 9, 0),
          description: 'Ekim Harcama',
        ),
        // Deleted should be excluded.
        tx(
          id: 't5',
          type: 'expense',
          amountKurus: 50000,
          occurredAt: DateTime(2026, 11, 22, 11, 0),
          description: 'Silinmiş',
          deletedAt: stamp,
        ),
      ];

      final groups = groupMoves(txs, MoveFilter(month: DateTime(2026, 11, 1)));

      expect(groups.length, 2);
      expect(groups[0].day, DateTime(2026, 11, 22));
      expect(groups[0].items.map((e) => e.id), ['t3']);
      expect(groups[0].totalKurus, -20000);

      expect(groups[1].day, DateTime(2026, 11, 20));
      expect(groups[1].items.map((e) => e.id), ['t2', 't1']);
      expect(groups[1].totalKurus, 55000);
    });

    test('filters by query with Turkish folding, accountId, and categoryId', () {
      final txs = [
        tx(
          id: 't_migros',
          accountId: 'card_is',
          categoryId: 'cat_exp_market',
          type: 'expense',
          amountKurus: 45000,
          occurredAt: DateTime(2026, 11, 20),
          description: 'MİGROS SANAL',
        ),
        tx(
          id: 't_cafe',
          accountId: 'acc_cash',
          categoryId: 'cat_exp_dining',
          type: 'expense',
          amountKurus: 15000,
          occurredAt: DateTime(2026, 11, 20),
          description: 'Starbucks',
        ),
      ];

      final byQuery = groupMoves(
        txs,
        MoveFilter(month: DateTime(2026, 11, 1), query: 'mig'),
      );
      expect(byQuery.length, 1);
      expect(byQuery.first.items.map((e) => e.id), ['t_migros']);

      final byAccount = groupMoves(
        txs,
        MoveFilter(month: DateTime(2026, 11, 1), accountId: 'acc_cash'),
      );
      expect(byAccount.length, 1);
      expect(byAccount.first.items.map((e) => e.id), ['t_cafe']);

      final byCategory = groupMoves(
        txs,
        MoveFilter(
          month: DateTime(2026, 11, 1),
          categoryId: 'cat_exp_market',
        ),
      );
      expect(byCategory.length, 1);
      expect(byCategory.first.items.map((e) => e.id), ['t_migros']);
    });
  });

  group('marksForMonth', () {
    test('clamps card dueDay 31 to Feb 28 in 2027 and emits closing mark', () {
      final marks = marksForMonth(
        DateTime(2027, 2, 1),
        rules: const [],
        cards: [cardPair(closingDay: 10, dueDay: 31)],
      );

      expect(marks[28], isNotNull);
      expect(
        marks[28]!.any((m) => m.kind == MarkKind.cardPayment),
        isTrue,
      );
      expect(marks[10], isNotNull);
      expect(
        marks[10]!.any((m) => m.kind == MarkKind.statementClosing),
        isTrue,
      );
    });

    test('includes active income and subscription marks, excludes cancelled', () {
      final marks = marksForMonth(
        DateTime(2026, 11, 1),
        rules: [
          recurringRule(
            id: 'r_inc',
            title: 'Maaş',
            kind: 'income',
            amountKurus: 1200000,
            dayOfMonth: 15,
          ),
          recurringRule(
            id: 'r_sub_active',
            title: 'Claude',
            kind: 'subscription',
            amountKurus: 100000,
            dayOfMonth: 5,
          ),
          recurringRule(
            id: 'r_sub_cancelled',
            title: 'HBO Max',
            kind: 'subscription',
            amountKurus: 11500,
            dayOfMonth: 28,
            isActive: false,
            cancelledAt: stamp,
          ),
          recurringRule(
            id: 'r_bill',
            title: 'İnternet',
            kind: 'bill',
            amountKurus: 50000,
            dayOfMonth: 12,
          ),
        ],
        cards: const [],
      );

      expect(marks[15]?.length, 1);
      expect(marks[15]!.first.kind, MarkKind.income);
      expect(marks[15]!.first.title, 'Maaş');
      expect(marks[15]!.first.amountKurus, 1200000);

      expect(marks[5]?.length, 1);
      expect(marks[5]!.first.kind, MarkKind.subscription);
      expect(marks[5]!.first.title, 'Claude');
      expect(marks[5]!.first.amountKurus, 100000);

      expect(marks[28], isNull);
      expect(marks[12], isNull);
    });
  });

  group('subscriptionCost', () {
    test('computes yearly cost and work hours from active income rules', () {
      final claude = recurringRule(
        id: 'r_claude',
        title: 'Claude',
        kind: 'subscription',
        amountKurus: 100000,
        dayOfMonth: 5,
      );
      final hbo = recurringRule(
        id: 'r_hbo',
        title: 'HBO Max',
        kind: 'subscription',
        amountKurus: 11500,
        dayOfMonth: 28,
      );
      final salary = recurringRule(
        id: 'r_inc',
        title: 'Maaş',
        kind: 'income',
        amountKurus: 1200000,
        dayOfMonth: 15,
      );

      // yearly = 100000 * 12 = 1200000; hourly = 1200000 / 173;
      // workHours = 1200000 / (1200000 / 173) = 173.0.
      final claudeCost = subscriptionCost(claude, [salary, claude, hbo]);
      expect(claudeCost.yearlyKurus, 1200000);
      expect(claudeCost.workHours, closeTo(173.0, 0.05));

      // yearly = 11500 * 12 = 138000; workHours = 138000 / (1200000 / 173) ≈ 19.895.
      final hboCost = subscriptionCost(hbo, [salary, claude, hbo]);
      expect(hboCost.yearlyKurus, 138000);
      expect(hboCost.workHours, closeTo(19.895, 0.05));
    });

    test('returns null workHours when there is no active income rule', () {
      final claude = recurringRule(
        id: 'r_claude',
        title: 'Claude',
        kind: 'subscription',
        amountKurus: 100000,
        dayOfMonth: 5,
      );
      final inactiveIncome = recurringRule(
        id: 'r_inc_old',
        title: 'Eski Maaş',
        kind: 'income',
        amountKurus: 1200000,
        isActive: false,
      );

      final cost = subscriptionCost(claude, [claude, inactiveIncome]);
      expect(cost.yearlyKurus, 1200000);
      expect(cost.workHours, isNull);
    });
  });
}
