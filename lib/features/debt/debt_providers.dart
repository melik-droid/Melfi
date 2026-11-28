import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/database_provider.dart';
import '../../core/financial_engine/debt_plan.dart';
import '../../core/financial_engine/debt_strategy_engine.dart';

const String kDebtStrategyKey = 'debt.strategy';
const String kDebtExtraKurusKey = 'debt.extraKurus';

/// Kapatma planı ayarları (strateji ve aylık ek ödeme tutarı).
class DebtSettings {
  const DebtSettings({
    this.strategy = DebtPayoffStrategy.avalanche,
    this.extraKurus = 0,
  });

  final DebtPayoffStrategy strategy;
  final int extraKurus;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DebtSettings &&
          strategy == other.strategy &&
          extraKurus == other.extraKurus;

  @override
  int get hashCode => Object.hash(strategy, extraKurus);
}

DebtSettings _parseDebtSettings(String? rawStrategy, String? rawExtra) {
  final strategy = rawStrategy == 'snowball'
      ? DebtPayoffStrategy.snowball
      : DebtPayoffStrategy.avalanche;
  final parsedExtra = int.tryParse(rawExtra ?? '') ?? 0;
  return DebtSettings(
    strategy: strategy,
    extraKurus: parsedExtra < 0 ? 0 : parsedExtra,
  );
}

/// `debt.strategy` ve `debt.extraKurus` ayarlarını varsayılanlarla birleştirir.
final debtSettingsProvider = StreamProvider<DebtSettings>((ref) {
  final db = ref.watch(databaseProvider);
  final controller = StreamController<DebtSettings>();

  var hasStrategy = false;
  var hasExtra = false;
  String? rawStrategy;
  String? rawExtra;
  DebtSettings? lastEmitted;

  void emitIfReady() {
    if (!hasStrategy || !hasExtra || controller.isClosed) return;
    final next = _parseDebtSettings(rawStrategy, rawExtra);
    if (next == lastEmitted) return;
    lastEmitted = next;
    controller.add(next);
  }

  final subStrategy = db.watchSetting(kDebtStrategyKey).listen(
    (value) {
      hasStrategy = true;
      rawStrategy = value;
      emitIfReady();
    },
    onError: controller.addError,
  );

  final subExtra = db.watchSetting(kDebtExtraKurusKey).listen(
    (value) {
      hasExtra = true;
      rawExtra = value;
      emitIfReady();
    },
    onError: controller.addError,
  );

  ref.onDispose(() {
    subStrategy.cancel();
    subExtra.cancel();
    controller.close();
  });

  return controller.stream;
});

Future<void> setDebtStrategy(WidgetRef ref, DebtPayoffStrategy s) {
  return ref.read(databaseProvider).putSetting(kDebtStrategyKey, s.name);
}

Future<void> setDebtExtra(WidgetRef ref, int kurus) {
  final clamped = kurus < 0 ? 0 : kurus;
  return ref
      .read(databaseProvider)
      .putSetting(kDebtExtraKurusKey, clamped.toString());
}

/// Veritabanı akışlarından kapatma planı borç listesini derler.
final planDebtsProvider = Provider<AsyncValue<List<PlanDebt>>>((ref) {
  final cardsAsync = ref.watch(creditCardsStreamProvider);
  final loansAsync = ref.watch(activeLoansStreamProvider);
  final kmhAsync = ref.watch(kmhAccountsStreamProvider);
  final personalAsync = ref.watch(personalDebtsStreamProvider);

  final all = <AsyncValue<Object?>>[
    cardsAsync,
    loansAsync,
    kmhAsync,
    personalAsync,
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

  return AsyncValue.data(
    planDebtsFrom(
      cards: cardsAsync.requireValue,
      loans: loansAsync.requireValue,
      kmh: kmhAsync.requireValue,
      personal: personalAsync.requireValue,
    ),
  );
});

/// Seçili strateji ve aylık ek ödeme ile kapatma simülasyonu.
final debtPlanProvider = Provider<AsyncValue<DebtStrategyResult>>((ref) {
  final debtsAsync = ref.watch(planDebtsProvider);
  final settingsAsync = ref.watch(debtSettingsProvider);

  if (debtsAsync.hasError) {
    return AsyncValue.error(debtsAsync.error!, debtsAsync.stackTrace!);
  }
  if (settingsAsync.hasError) {
    return AsyncValue.error(settingsAsync.error!, settingsAsync.stackTrace!);
  }
  if (debtsAsync.isLoading || settingsAsync.isLoading) {
    return const AsyncValue.loading();
  }

  final debts = debtsAsync.requireValue;
  final settings = settingsAsync.requireValue;
  return AsyncValue.data(
    DebtStrategyEngine.simulate(
      debts: [for (final d in debts) d.item],
      monthlyExtraBudgetKurus: settings.extraKurus,
      strategy: settings.strategy,
    ),
  );
});

/// Çığ ve Kartopu stratejilerinin karşılaştırması.
final debtComparisonProvider = Provider<AsyncValue<DebtStrategyComparison>>((
  ref,
) {
  final debtsAsync = ref.watch(planDebtsProvider);
  final settingsAsync = ref.watch(debtSettingsProvider);

  if (debtsAsync.hasError) {
    return AsyncValue.error(debtsAsync.error!, debtsAsync.stackTrace!);
  }
  if (settingsAsync.hasError) {
    return AsyncValue.error(settingsAsync.error!, settingsAsync.stackTrace!);
  }
  if (debtsAsync.isLoading || settingsAsync.isLoading) {
    return const AsyncValue.loading();
  }

  final debts = debtsAsync.requireValue;
  final settings = settingsAsync.requireValue;
  return AsyncValue.data(
    DebtStrategyEngine.compareStrategies(
      debts: [for (final d in debts) d.item],
      monthlyExtraBudgetKurus: settings.extraKurus,
    ),
  );
});

/// TCMB politika faizi (Plan 7'ye kadar null).
final policyRateProvider = Provider<double?>((ref) => null);
