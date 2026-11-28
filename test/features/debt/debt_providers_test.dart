import 'dart:async';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/theme.dart';
import 'package:melfi/core/database/app_database.dart';
import 'package:melfi/core/database/database_provider.dart';
import 'package:melfi/core/financial_engine/cash_flow_engine.dart';
import 'package:melfi/core/financial_engine/debt_plan.dart';
import 'package:melfi/core/financial_engine/debt_strategy_engine.dart';
import 'package:melfi/features/debt/debt_providers.dart';
import 'package:melfi/features/home/home_providers.dart';
import 'package:melfi/features/home/widgets/breakdown.dart';

void main() {
  final fixedToday = DateTime(2026, 11, 27);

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

  /// Real Drift I/O does not run inside testWidgets' fake-async zone, so let
  /// it progress on the real clock, then rebuild with the results.
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 3; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump();
    }
  }

  Future<void> unmountAndFlushDrift(WidgetTester t) async {
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(milliseconds: 1));
  }

  group('Debt settings and providers', () {
    late AppDatabase db;

    setUp(() {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('debtSettingsProvider emits defaults on an empty DB', () async {
      final container = ProviderContainer(
        overrides: [databaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      final settings = await waitForData(container, debtSettingsProvider);
      expect(settings.strategy, DebtPayoffStrategy.avalanche);
      expect(settings.extraKurus, 0);
      expect(container.read(policyRateProvider), isNull);
    });

    testWidgets(
      'setDebtExtra and setDebtStrategy persist and update debtSettingsProvider',
      (t) async {
        late WidgetRef capturedRef;
        AsyncValue<DebtSettings>? latest;

        await t.pumpWidget(
          ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              theme: buildLightTheme(),
              home: Consumer(
                builder: (context, ref, _) {
                  capturedRef = ref;
                  latest = ref.watch(debtSettingsProvider);
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        );
        await settle(t);

        expect(latest?.requireValue.strategy, DebtPayoffStrategy.avalanche);
        expect(latest?.requireValue.extraKurus, 0);

        await t.runAsync(() => setDebtExtra(capturedRef, 200000));
        await t.runAsync(
          () => setDebtStrategy(capturedRef, DebtPayoffStrategy.snowball),
        );
        await settle(t);

        expect(latest?.requireValue.extraKurus, 200000);
        expect(latest?.requireValue.strategy, DebtPayoffStrategy.snowball);

        await unmountAndFlushDrift(t);
      },
    );

    test(
      'setting extra to ₺2.000 lowers current free by ₺2.000 and updates debt-free month',
      () async {
        // Seed user's income, subscriptions, and a card + extra balance scenario
        // where extra ₺2.000 lowers current free by ₺2.000 and moves debt-free month.
        await db.createRecurringRule(
          title: 'Maaş',
          type: 'income',
          accountId: 'acc_isbank_checking',
          amountKurus: 1200000,
          dayOfMonth: 15,
        );
        await db.createRecurringRule(
          title: 'Claude',
          type: 'expense',
          kind: 'subscription',
          accountId: 'acc_isbank_checking',
          amountKurus: 100000,
          dayOfMonth: 5,
        );
        await db.createRecurringRule(
          title: 'HBO Max',
          type: 'expense',
          kind: 'subscription',
          accountId: 'acc_isbank_checking',
          amountKurus: 11500,
          dayOfMonth: 28,
        );
        await db.createCreditCard(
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
        // Add a personal debt with 0 minimum so extra 200000 moves payoff from 5 to 4 months.
        await db.createPersonalDebt(
          personName: 'Arkadaş',
          direction: 'i_owe',
          totalAmountKurus: 2500000,
        );

        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            todayProvider.overrideWithValue(fixedToday),
          ],
        );
        addTearDown(container.dispose);

        final initialFlow = await waitForData(
          container,
          selectedMonthFlowProvider,
        );
        final initialPlan = await waitForData(container, debtPlanProvider);
        final initialFreeDate = debtFreeDate(initialPlan, fixedToday);

        expect(initialFlow.freeKurus, -612511);
        expect(initialFlow.debtExtraKurus, 0);
        expect(initialFreeDate, isNotNull);

        await db.putSetting('debt.extraKurus', '200000');

        final updatedFlow = await waitForData(
          container,
          selectedMonthFlowProvider,
          where: (f) => f.debtExtraKurus == 200000,
        );
        final updatedPlan = await waitForData(
          container,
          debtPlanProvider,
          where: (p) => p.totalInterestPaidKurus < initialPlan.totalInterestPaidKurus,
        );
        final updatedFreeDate = debtFreeDate(updatedPlan, fixedToday);

        expect(updatedFlow.freeKurus, -812511);
        expect(updatedFreeDate, isNotNull);
        expect(updatedFreeDate!.isBefore(initialFreeDate!), isTrue);

        final comparison = await waitForData(container, debtComparisonProvider);
        expect(
          comparison.avalanche.totalInterestPaidKurus,
          lessThanOrEqualTo(comparison.snowball.totalInterestPaidKurus),
        );
      },
    );

    test(
      'cashFlowInputsProvider stays loading while debtSettingsProvider is loading',
      () async {
        final pendingSettings = StreamController<DebtSettings>.broadcast();
        addTearDown(pendingSettings.close);

        final container = ProviderContainer(
          overrides: [
            todayProvider.overrideWithValue(fixedToday),
            recurringRulesStreamProvider.overrideWith(
              (ref) => Stream.value(const <RecurringRule>[]),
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
            debtSettingsProvider.overrideWith((ref) => pendingSettings.stream),
          ],
        );
        addTearDown(container.dispose);

        final sub = container.listen(cashFlowInputsProvider, (_, _) {});
        addTearDown(sub.close);

        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(container.read(cashFlowInputsProvider).isLoading, isTrue);

        pendingSettings.add(const DebtSettings(extraKurus: 150000));
        final resolved = await waitForData(container, cashFlowInputsProvider);
        expect(resolved.debtExtraKurus, 150000);
      },
    );
  });

  group('BreakdownContent', () {
    testWidgets('shows Ek borç ödemesi only when debtExtraKurus is above 0', (
      t,
    ) async {
      final flowWithoutExtra = MonthFlow(
        month: DateTime(2026, 11, 1),
        incomeKurus: 1200000,
        billsKurus: 111500,
        installmentsKurus: 0,
        loansKurus: 0,
        cardMinimumKurus: 1701011,
        debtExtraKurus: 0,
        spentKurus: 0,
        isEstimate: false,
        isFuture: false,
      );

      await t.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: Scaffold(body: BreakdownContent(flow: flowWithoutExtra)),
        ),
      );
      expect(find.text('Ek borç ödemesi'), findsNothing);

      final flowWithExtra = MonthFlow(
        month: DateTime(2026, 11, 1),
        incomeKurus: 1200000,
        billsKurus: 111500,
        installmentsKurus: 0,
        loansKurus: 0,
        cardMinimumKurus: 1701011,
        debtExtraKurus: 200000,
        spentKurus: 0,
        isEstimate: false,
        isFuture: false,
      );

      await t.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: Scaffold(body: BreakdownContent(flow: flowWithExtra)),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Ek borç ödemesi'), findsOneWidget);
      expect(find.text('-₺2.000,00'), findsOneWidget);
      expect(find.text('-₺8.125,11'), findsOneWidget);
    });
  });
}
