import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/database/app_database.dart';
import 'package:melfi/core/database/database_provider.dart';
import 'package:melfi/features/debt/debt_providers.dart';
import 'package:melfi/features/home/home_providers.dart';

import '../../support/overrides.dart';

void main() {
  final fixedToday = DateTime(2026, 11, 27);

  Future<T> waitForData<T>(
    ProviderContainer container,
    Provider<AsyncValue<T>> provider,
  ) async {
    final completer = Completer<T>();
    final sub = container.listen(provider, (_, next) {
      if (completer.isCompleted) return;
      if (next.hasValue) {
        completer.complete(next.requireValue);
      } else if (next.hasError) {
        completer.completeError(next.error!, next.stackTrace);
      }
    }, fireImmediately: true);
    addTearDown(sub.close);
    return completer.future.timeout(const Duration(seconds: 2));
  }

  group('Home providers', () {
    test(
      'selectedMonthProvider starts at first of today and steps next/previous',
      () {
        final container = ProviderContainer(
          overrides: [
            ...emptyDbOverrides,
            todayProvider.overrideWithValue(fixedToday),
          ],
        );
        addTearDown(container.dispose);

        expect(container.read(selectedMonthProvider), DateTime(2026, 11, 1));

        container.read(selectedMonthProvider.notifier).next();
        expect(container.read(selectedMonthProvider), DateTime(2026, 12, 1));

        container.read(selectedMonthProvider.notifier).previous();
        container.read(selectedMonthProvider.notifier).previous();
        expect(container.read(selectedMonthProvider), DateTime(2026, 10, 1));
      },
    );

    test('projectionProvider resolves to 12 months', () async {
      final container = ProviderContainer(
        overrides: [
          ...emptyDbOverrides,
          todayProvider.overrideWithValue(fixedToday),
        ],
      );
      addTearDown(container.dispose);

      final projection = await waitForData(container, projectionProvider);
      expect(projection.length, 12);
      expect(projection.first.month, DateTime(2026, 11, 1));
      expect(projection.last.month, DateTime(2027, 10, 1));
    });

    test(
      'cashFlowInputsProvider stays loading while any input is loading',
      () async {
        final pendingRules = StreamController<List<RecurringRule>>.broadcast();
        addTearDown(pendingRules.close);

        final container = ProviderContainer(
          overrides: [
            todayProvider.overrideWithValue(fixedToday),
            recurringRulesStreamProvider.overrideWith(
              (ref) => pendingRules.stream,
            ),
            monthTransactionsProvider.overrideWith(
              (ref, month) => Stream.value(const <Transaction>[]),
            ),
            monthSavingsMovesProvider.overrideWith(
              (ref, month) => Stream.value(const <SavingsMove>[]),
            ),
            creditCardsStreamProvider.overrideWith(
              (ref) => Stream.value(const <(Account, CreditCardProfile)>[]),
            ),
            upcomingInstallmentsStreamProvider.overrideWith(
              (ref) => Stream.value(const <InstallmentItem>[]),
            ),
            activeLoansStreamProvider.overrideWith(
              (ref) => Stream.value(const <Loan>[]),
            ),
            kmhAccountsStreamProvider.overrideWith(
              (ref) => Stream.value(const <(Account, KmhProfile)>[]),
            ),
            personalDebtsStreamProvider.overrideWith(
              (ref) => Stream.value(const <PersonalDebt>[]),
            ),
            monthBudgetsProvider.overrideWith(
              (ref, yearMonth) => Stream.value(const <Budget>[]),
            ),
            debtSettingsProvider.overrideWith(
              (ref) => Stream.value(const DebtSettings()),
            ),
          ],
        );
        addTearDown(container.dispose);

        final sub = container.listen(cashFlowInputsProvider, (_, _) {});
        addTearDown(sub.close);

        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(container.read(cashFlowInputsProvider).isLoading, isTrue);

        pendingRules.add(const []);
        final resolved = await waitForData(container, cashFlowInputsProvider);
        expect(resolved.today, fixedToday);
      },
    );

    test(
      'combines budgets into livingBudgetKurus and deduplicates transactions',
      () async {
        final stamp = DateTime(2026, 11, 1);
        final sharedTx = Transaction(
          id: 'tx_1',
          accountId: 'acc_cash',
          type: 'expense',
          amountKurus: 25000,
          occurredAt: DateTime(2026, 11, 5),
          description: 'Market',
          isFixed: false,
          needsReview: false,
          createdAt: stamp,
          updatedAt: stamp,
        );
        final octTx = Transaction(
          id: 'tx_2',
          accountId: 'acc_cash',
          type: 'expense',
          amountKurus: 15000,
          occurredAt: DateTime(2026, 10, 8),
          description: 'Kafe',
          isFixed: false,
          needsReview: false,
          createdAt: stamp,
          updatedAt: stamp,
        );

        final container = ProviderContainer(
          overrides: [
            todayProvider.overrideWithValue(fixedToday),
            recurringRulesStreamProvider.overrideWith(
              (ref) => Stream.value(const <RecurringRule>[]),
            ),
            creditCardsStreamProvider.overrideWith(
              (ref) => Stream.value(const <(Account, CreditCardProfile)>[]),
            ),
            upcomingInstallmentsStreamProvider.overrideWith(
              (ref) => Stream.value(const <InstallmentItem>[]),
            ),
            activeLoansStreamProvider.overrideWith(
              (ref) => Stream.value(const <Loan>[]),
            ),
            kmhAccountsStreamProvider.overrideWith(
              (ref) => Stream.value(const <(Account, KmhProfile)>[]),
            ),
            personalDebtsStreamProvider.overrideWith(
              (ref) => Stream.value(const <PersonalDebt>[]),
            ),
            debtSettingsProvider.overrideWith(
              (ref) => Stream.value(const DebtSettings()),
            ),
            monthSavingsMovesProvider.overrideWith(
              (ref, month) => Stream.value(const <SavingsMove>[]),
            ),
            monthTransactionsProvider.overrideWith((ref, month) {
              if (month == DateTime(2026, 11, 1)) {
                return Stream.value([sharedTx]);
              }
              if (month == DateTime(2026, 10, 1)) {
                // Also emit sharedTx to verify deduplication by id.
                return Stream.value([sharedTx, octTx]);
              }
              return Stream.value(const <Transaction>[]);
            }),
            monthBudgetsProvider.overrideWith((ref, yearMonth) {
              if (yearMonth == '2026-11') {
                return Stream.value([
                  Budget(
                    id: 'b1',
                    categoryId: 'cat_exp_market',
                    yearMonth: '2026-11',
                    limitKurus: 200000,
                    updatedAt: stamp,
                  ),
                  Budget(
                    id: 'b2',
                    categoryId: 'cat_exp_dining',
                    yearMonth: '2026-11',
                    limitKurus: 150000,
                    updatedAt: stamp,
                  ),
                ]);
              }
              return Stream.value(const <Budget>[]);
            }),
          ],
        );
        addTearDown(container.dispose);

        container.read(selectedMonthProvider.notifier).previous();

        final inputs = await waitForData(container, cashFlowInputsProvider);
        expect(inputs.livingBudgetKurus, 350000);
        expect(inputs.transactions.map((t) => t.id).toSet(), {'tx_1', 'tx_2'});
        expect(inputs.transactions.length, 2);

        final octFlow = await waitForData(container, selectedMonthFlowProvider);
        expect(octFlow.month, DateTime(2026, 10, 1));
        expect(octFlow.spentKurus, 15000);

        final upcoming = await waitForData(container, upcomingProvider);
        expect(upcoming, isEmpty);

        final todos = await waitForData(container, todosProvider);
        expect(todos.first.title, 'Gelirini ekle');
      },
    );
  });
}
