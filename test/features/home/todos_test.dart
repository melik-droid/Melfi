import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/database/app_database.dart';
import 'package:melfi/core/financial_engine/cash_flow_engine.dart';
import 'package:melfi/features/home/todos.dart';

void main() {
  final stamp = DateTime(2026, 11, 1);

  RecurringRule rule({
    required String id,
    required String title,
    required String type,
    required int amountKurus,
    int dayOfMonth = 15,
  }) {
    return RecurringRule(
      id: id,
      title: title,
      type: type,
      kind: type == 'income' ? 'income' : 'bill',
      accountId: 'acc_checking',
      amountKurus: amountKurus,
      dayOfMonth: dayOfMonth,
      isFixed: true,
      isActive: true,
      updatedAt: stamp,
    );
  }

  (Account, CreditCardProfile) cardPair({
    String id = 'card_is',
    String name = 'İş Bankası',
    required int balanceKurus,
    int closingDay = 10,
    int dueDay = 20,
    double minPaymentRate = 0.40,
  }) {
    final account = Account(
      id: id,
      name: name,
      type: 'credit_card',
      bankName: name,
      currency: 'TRY',
      balanceKurus: balanceKurus,
      colorHex: 0xFF1E3A8A,
      isArchived: false,
      createdAt: stamp,
      updatedAt: stamp,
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

  Transaction tx({
    required String id,
    required String type,
    required int amountKurus,
    required DateTime occurredAt,
    String accountId = 'acc_checking',
    String? counterpartyAccountId,
  }) {
    return Transaction(
      id: id,
      accountId: accountId,
      counterpartyAccountId: counterpartyAccountId,
      type: type,
      amountKurus: amountKurus,
      occurredAt: occurredAt,
      description: 'Ödeme',
      isFixed: false,
      needsReview: false,
      createdAt: stamp,
      updatedAt: stamp,
    );
  }

  Loan loan({
    String id = 'loan_1',
    String name = 'İhtiyaç Kredisi',
    required DateTime firstDueDate,
    int termMonths = 12,
    int paidInstallments = 0,
    int monthlyInstallmentKurus = 250000,
    bool isClosed = false,
  }) {
    return Loan(
      id: id,
      name: name,
      loanType: 'consumer',
      principalKurus: monthlyInstallmentKurus * termMonths,
      remainingPrincipalKurus: monthlyInstallmentKurus * termMonths,
      monthlyInterestRate: 0.0399,
      kkdfRate: 0.15,
      bsmvRate: 0.15,
      termMonths: termMonths,
      paidInstallments: paidInstallments,
      monthlyInstallmentKurus: monthlyInstallmentKurus,
      firstDueDate: firstDueDate,
      isClosed: isClosed,
      createdAt: stamp,
      updatedAt: stamp,
    );
  }

  group('buildTodos', () {
    test('first item is Gelirini ekle when there is no income rule', () {
      final today = DateTime(2026, 11, 12);
      final inputs = CashFlowInputs(today: today);
      final current = CashFlowEngine.monthFlow(DateTime(2026, 11, 1), inputs);

      final todos = buildTodos(inputs, current);

      expect(todos, isNotEmpty);
      expect(todos.first.title, 'Gelirini ekle');
      expect(todos.first.amountKurus, isNull);
      expect(todos.first.route, '/money');
    });

    test('user case produces card minimum and deficit to-dos', () {
      final today = DateTime(2026, 11, 12);
      final inputs = CashFlowInputs(
        today: today,
        rules: [
          rule(
            id: 'r_inc',
            title: 'Maaş',
            type: 'income',
            amountKurus: 1200000,
          ),
          rule(
            id: 'r_claude',
            title: 'Claude',
            type: 'expense',
            amountKurus: 100000,
          ),
          rule(
            id: 'r_hbo',
            title: 'HBO Max',
            type: 'expense',
            amountKurus: 11500,
          ),
        ],
        cards: [
          cardPair(
            name: 'İş Bankası',
            balanceKurus: -4252528,
            closingDay: 10,
            dueDay: 20,
            minPaymentRate: 0.40,
          ),
        ],
      );
      final current = CashFlowEngine.monthFlow(DateTime(2026, 11, 1), inputs);

      final todos = buildTodos(inputs, current);

      expect(todos.length, 2);
      expect(todos[0].title, 'İş Bankası asgari ödemesi');
      expect(todos[0].amountKurus, 1701011);
      expect(todos[0].route, '/debt/card/card_is');

      expect(todos[1].title, 'Bu ay açık var');
      expect(todos[1].amountKurus, 612511);
      expect(todos[1].route, '/plan');
    });

    test('empty list with sufficient income and no cards or loans', () {
      final today = DateTime(2026, 11, 12);
      final inputs = CashFlowInputs(
        today: today,
        rules: [
          rule(
            id: 'r_inc',
            title: 'Maaş',
            type: 'income',
            amountKurus: 5000000,
          ),
        ],
      );
      final current = CashFlowEngine.monthFlow(DateTime(2026, 11, 1), inputs);

      expect(buildTodos(inputs, current), isEmpty);
    });

    test('card payment reduces remaining and clears when minimum met', () {
      final today = DateTime(2026, 11, 12);
      final card = cardPair(
        id: 'card_1',
        name: 'Garanti',
        balanceKurus: -1000000,
        dueDay: 20,
        minPaymentRate: 0.40,
      );

      // Partial payment of 150000 -> minimum is 400000, remaining 250000.
      final partialInputs = CashFlowInputs(
        today: today,
        rules: [
          rule(id: 'r_inc', title: 'Maaş', type: 'income', amountKurus: 5000000),
        ],
        cards: [card],
        transactions: [
          tx(
            id: 'tx_1',
            type: 'card_payment',
            amountKurus: 150000,
            occurredAt: DateTime(2026, 11, 10),
            counterpartyAccountId: 'card_1',
          ),
        ],
      );
      final partialFlow = CashFlowEngine.monthFlow(
        DateTime(2026, 11, 1),
        partialInputs,
      );
      final partialTodos = buildTodos(partialInputs, partialFlow);
      expect(partialTodos.length, 1);
      expect(partialTodos.first.title, 'Garanti asgari ödemesi');
      expect(partialTodos.first.amountKurus, 250000);

      // Payment meeting minimum -> no card todo.
      final fullInputs = CashFlowInputs(
        today: today,
        rules: [
          rule(id: 'r_inc', title: 'Maaş', type: 'income', amountKurus: 5000000),
        ],
        cards: [card],
        transactions: [
          tx(
            id: 'tx_2',
            type: 'card_payment',
            amountKurus: 400000,
            occurredAt: DateTime(2026, 11, 10),
            counterpartyAccountId: 'card_1',
          ),
        ],
      );
      final fullFlow = CashFlowEngine.monthFlow(
        DateTime(2026, 11, 1),
        fullInputs,
      );
      expect(buildTodos(fullInputs, fullFlow), isEmpty);
    });

    test('includes unpaid loan installment this month and skips paid ones', () {
      final today = DateTime(2026, 11, 12);
      final inputs = CashFlowInputs(
        today: today,
        rules: [
          rule(id: 'r_inc', title: 'Maaş', type: 'income', amountKurus: 5000000),
        ],
        loans: [
          // Oct = k0, Nov = k1. paidInstallments = 1 -> k=1 >= 1 -> unpaid.
          loan(
            id: 'loan_unpaid',
            name: 'İhtiyaç Kredisi',
            firstDueDate: DateTime(2026, 10, 5),
            termMonths: 6,
            paidInstallments: 1,
            monthlyInstallmentKurus: 250000,
          ),
          // Oct = k0, Nov = k1. paidInstallments = 2 -> k=1 < 2 -> already paid.
          loan(
            id: 'loan_paid',
            name: 'Ödenmiş Kredi',
            firstDueDate: DateTime(2026, 10, 5),
            termMonths: 6,
            paidInstallments: 2,
            monthlyInstallmentKurus: 150000,
          ),
        ],
      );
      final current = CashFlowEngine.monthFlow(DateTime(2026, 11, 1), inputs);

      final todos = buildTodos(inputs, current);

      expect(todos.length, 1);
      expect(todos.first.title, 'İhtiyaç Kredisi taksiti');
      expect(todos.first.amountKurus, 250000);
      expect(todos.first.route, '/debt');
    });

    test('overdue unpaid card stays with a late note', () {
      final inputs = CashFlowInputs(
        today: DateTime(2026, 11, 27),
        rules: [
          rule(id: 'r1', title: 'Maaş', type: 'income', amountKurus: 5000000),
        ],
        cards: [cardPair(balanceKurus: -100000)],
      );
      final current = CashFlowEngine.monthFlow(DateTime(2026, 11, 1), inputs);
      final todos = buildTodos(inputs, current);
      expect(todos.first.title, 'İş Bankası asgari ödemesi');
      expect(todos.first.amountKurus, 40000);
      expect(todos.first.subtitle, 'Son ödeme günü geçti');
    });

    test('orders items: income, card, loan, deficit', () {
      final today = DateTime(2026, 11, 12);
      final inputs = CashFlowInputs(
        today: today,
        cards: [
          cardPair(name: 'İş Bankası', balanceKurus: -1000000, dueDay: 20),
        ],
        loans: [
          loan(
            name: 'Konut Kredisi',
            firstDueDate: DateTime(2026, 11, 15),
            monthlyInstallmentKurus: 300000,
          ),
        ],
      );
      final current = CashFlowEngine.monthFlow(DateTime(2026, 11, 1), inputs);

      final todos = buildTodos(inputs, current);

      expect(todos.map((t) => t.title).toList(), [
        'Gelirini ekle',
        'İş Bankası asgari ödemesi',
        'Konut Kredisi taksiti',
        'Bu ay açık var',
      ]);
    });
  });
}
