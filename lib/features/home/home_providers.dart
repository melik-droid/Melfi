import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../../core/financial_engine/cash_flow_engine.dart';
import '../debt/debt_providers.dart';
import 'todos.dart';
import 'upcoming.dart';

/// Testlerde sabitlenebilen bugünün tarihi.
final todayProvider = Provider<DateTime>((ref) => DateTime.now());

/// Özet ekranında seçili ay (her zaman ayın 1'i).
class SelectedMonth extends Notifier<DateTime> {
  @override
  DateTime build() {
    final today = ref.watch(todayProvider);
    return DateTime(today.year, today.month, 1);
  }

  void previous() {
    state = DateTime(state.year, state.month - 1, 1);
  }

  void next() {
    state = DateTime(state.year, state.month + 1, 1);
  }
}

final selectedMonthProvider = NotifierProvider<SelectedMonth, DateTime>(
  SelectedMonth.new,
);

/// Veritabanı akışlarından `CashFlowInputs` derler.
final cashFlowInputsProvider = Provider<AsyncValue<CashFlowInputs>>((ref) {
  final today = ref.watch(todayProvider);
  final currentMonth = DateTime(today.year, today.month, 1);
  final selectedMonth = ref.watch(selectedMonthProvider);
  final yearMonth =
      '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}';

  final rulesAsync = ref.watch(recurringRulesStreamProvider);
  final currentTxAsync = ref.watch(monthTransactionsProvider(currentMonth));
  final selectedTxAsync = selectedMonth == currentMonth
      ? currentTxAsync
      : ref.watch(monthTransactionsProvider(selectedMonth));
  final currentSavingsAsync = ref.watch(
    monthSavingsMovesProvider(currentMonth),
  );
  final selectedSavingsAsync = selectedMonth == currentMonth
      ? currentSavingsAsync
      : ref.watch(monthSavingsMovesProvider(selectedMonth));
  final cardsAsync = ref.watch(creditCardsStreamProvider);
  final installmentsAsync = ref.watch(upcomingInstallmentsStreamProvider);
  final loansAsync = ref.watch(activeLoansStreamProvider);
  final budgetsAsync = ref.watch(monthBudgetsProvider(yearMonth));
  final debtSettingsAsync = ref.watch(debtSettingsProvider);
  final debtPlanAsync = ref.watch(debtPlanProvider);

  final all = <AsyncValue<Object?>>[
    rulesAsync,
    currentTxAsync,
    selectedTxAsync,
    currentSavingsAsync,
    selectedSavingsAsync,
    cardsAsync,
    installmentsAsync,
    loansAsync,
    budgetsAsync,
    debtSettingsAsync,
    debtPlanAsync,
  ];

  for (final item in all) {
    if (item.hasError) {
      return AsyncValue.error(item.error!, item.stackTrace!);
    }
  }
  for (final item in all) {
    if (item.isLoading) {
      return const AsyncValue.loading();
    }
  }

  final txById = <String, Transaction>{};
  for (final tx in currentTxAsync.requireValue) {
    txById[tx.id] = tx;
  }
  for (final tx in selectedTxAsync.requireValue) {
    txById[tx.id] = tx;
  }

  final savingsById = <String, SavingsMove>{};
  for (final move in currentSavingsAsync.requireValue) {
    savingsById[move.id] = move;
  }
  for (final move in selectedSavingsAsync.requireValue) {
    savingsById[move.id] = move;
  }

  var livingBudgetKurus = 0;
  for (final budget in budgetsAsync.requireValue) {
    if (budget.deletedAt == null) {
      livingBudgetKurus += budget.limitKurus;
    }
  }

  return AsyncValue.data(
    CashFlowInputs(
      today: today,
      rules: rulesAsync.requireValue,
      transactions: txById.values.toList(growable: false),
      cards: cardsAsync.requireValue,
      installmentItems: installmentsAsync.requireValue,
      loans: loansAsync.requireValue,
      savingsMoves: savingsById.values.toList(growable: false),
      livingBudgetKurus: livingBudgetKurus,
      debtExtraKurus: debtSettingsAsync.requireValue.extraKurus,
      debtPaymentByMonth: debtPlanAsync.requireValue.paymentByMonth,
    ),
  );
});

final selectedMonthFlowProvider = Provider<AsyncValue<MonthFlow>>((ref) {
  final selectedMonth = ref.watch(selectedMonthProvider);
  final inputsAsync = ref.watch(cashFlowInputsProvider);
  return inputsAsync.whenData(
    (inputs) => CashFlowEngine.monthFlow(selectedMonth, inputs),
  );
});

final projectionProvider = Provider<AsyncValue<List<MonthFlow>>>((ref) {
  final inputsAsync = ref.watch(cashFlowInputsProvider);
  return inputsAsync.whenData(CashFlowEngine.projection);
});

final upcomingProvider = Provider<AsyncValue<List<UpcomingPayment>>>((ref) {
  final inputsAsync = ref.watch(cashFlowInputsProvider);
  return inputsAsync.whenData(buildUpcoming);
});

final todosProvider = Provider<AsyncValue<List<HomeTodo>>>((ref) {
  final inputsAsync = ref.watch(cashFlowInputsProvider);
  return inputsAsync.whenData((inputs) {
    final currentMonth = DateTime(inputs.today.year, inputs.today.month, 1);
    final currentFlow = CashFlowEngine.monthFlow(currentMonth, inputs);
    return buildTodos(inputs, currentFlow);
  });
});
