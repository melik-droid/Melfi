import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../../core/financial_engine/cash_flow_engine.dart';
import '../../core/financial_engine/plan_engine.dart';
import '../debt/debt_providers.dart';
import '../home/home_providers.dart';

/// Id of the emergency-fund goal row (created on the first "Ayırdım").
const String kEmergencyGoalId = 'goal_emergency';
const String kPlanModeKey = 'plan.mode';

String yearMonthOf(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';

/// Sum of active income rules: the "I" of the salary split.
final incomeKurusProvider = Provider<AsyncValue<int>>((ref) {
  return ref.watch(cashFlowInputsProvider).whenData((inputs) {
    var sum = 0;
    for (final r in inputs.rules) {
      if (r.isActive && r.deletedAt == null && r.type == 'income') {
        sum += r.amountKurus;
      }
    }
    return sum;
  });
});

/// Today's month flow (Plan works on the current month, not Özet's picker).
final currentMonthFlowProvider = Provider<AsyncValue<MonthFlow>>((ref) {
  final today = ref.watch(todayProvider);
  return ref
      .watch(cashFlowInputsProvider)
      .whenData(
        (inputs) => CashFlowEngine.monthFlow(
          DateTime(today.year, today.month, 1),
          inputs,
        ),
      );
});

final currentBudgetsProvider = Provider<AsyncValue<List<Budget>>>((ref) {
  final today = ref.watch(todayProvider);
  return ref.watch(monthBudgetsProvider(yearMonthOf(today)));
});

final requiredMonthlyProvider = Provider<AsyncValue<int>>((ref) {
  final flow = ref.watch(currentMonthFlowProvider);
  final budgets = ref.watch(currentBudgetsProvider);
  if (flow.isLoading || budgets.isLoading) return const AsyncValue.loading();
  if (flow.hasError) return AsyncValue.error(flow.error!, flow.stackTrace!);
  if (budgets.hasError) {
    return AsyncValue.error(budgets.error!, budgets.stackTrace!);
  }
  return AsyncValue.data(
    requiredMonthlyKurus(flow.requireValue, budgets.requireValue),
  );
});

/// `(current, target)` of the emergency fund.
final emergencyProvider = Provider<AsyncValue<(int, int)>>((ref) {
  final goals = ref.watch(savingsGoalsStreamProvider);
  final required = ref.watch(requiredMonthlyProvider);
  if (goals.isLoading || required.isLoading) return const AsyncValue.loading();
  if (goals.hasError) return AsyncValue.error(goals.error!, goals.stackTrace!);
  if (required.hasError) {
    return AsyncValue.error(required.error!, required.stackTrace!);
  }
  var current = 0;
  for (final g in goals.requireValue) {
    if (g.id == kEmergencyGoalId && g.deletedAt == null) {
      current = g.currentAmountKurus;
    }
  }
  return AsyncValue.data((current, emergencyTargetKurus(required.requireValue)));
});

final planModeProvider = Provider<AsyncValue<PlanMode>>((ref) {
  return ref
      .watch(settingProvider(kPlanModeKey))
      .whenData((v) => v == PlanMode.strict.name ? PlanMode.strict : PlanMode.flex);
});

Future<void> setPlanMode(WidgetRef ref, PlanMode mode) {
  return ref.read(databaseProvider).putSetting(kPlanModeKey, mode.name);
}

final salarySplitProvider = Provider<AsyncValue<SalarySplit>>((ref) {
  final income = ref.watch(incomeKurusProvider);
  final flow = ref.watch(currentMonthFlowProvider);
  final budgets = ref.watch(currentBudgetsProvider);
  final emergency = ref.watch(emergencyProvider);
  final debts = ref.watch(planDebtsProvider);
  final mode = ref.watch(planModeProvider);
  final all = <AsyncValue<Object?>>[income, flow, budgets, emergency, debts, mode];
  for (final a in all) {
    if (a.hasError) return AsyncValue.error(a.error!, a.stackTrace!);
  }
  for (final a in all) {
    if (a.isLoading) return const AsyncValue.loading();
  }
  return AsyncValue.data(
    splitSalary(
      incomeKurus: income.requireValue,
      current: flow.requireValue,
      effectiveBudgets: budgets.requireValue,
      emergencyKurus: emergency.requireValue.$1,
      debts: debts.requireValue,
      mode: mode.requireValue,
    ),
  );
});

final roadmapStepProvider = Provider<AsyncValue<int>>((ref) {
  return ref.watch(salarySplitProvider).whenData((s) => s.step);
});
