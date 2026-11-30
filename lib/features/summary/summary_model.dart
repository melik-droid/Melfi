import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/today.dart';
import '../../domain/year_month.dart';
import '../debts/debts_model.dart';
import '../ledger/ledger_model.dart';
import '../recurring/recurring_model.dart';
import '../wallet/wallet_model.dart';
import 'summary_doc.dart';

/// Everything a month's document is written from, once all of it is read.
final summaryDataProvider = Provider.autoDispose
    .family<AsyncValue<SummaryData>, YearMonth>((ref, month) {
      final moves = ref.watch(allMovesProvider);
      final categories = ref.watch(categoriesProvider);
      final names = ref.watch(namesProvider);
      final purchases = ref.watch(purchasesProvider);
      final wallet = ref.watch(walletProvider);
      final debts = ref.watch(debtsProvider);
      final rules = ref.watch(rulesProvider);
      final written = ref.watch(writtenProvider);
      final parts = <AsyncValue<Object?>>[
        moves,
        categories,
        names,
        purchases,
        wallet,
        debts,
        rules,
        written,
      ];
      for (final p in parts) {
        if (p.hasError) return AsyncError(p.error!, p.stackTrace!);
      }
      if (parts.any((p) => !p.hasValue)) return const AsyncLoading();
      return AsyncData(
        SummaryData(
          month: month,
          today: ref.watch(todayProvider),
          moves: moves.requireValue,
          categories: categories.requireValue,
          names: names.requireValue,
          purchases: purchases.requireValue,
          wallet: wallet.requireValue,
          debts: debts.requireValue,
          rules: ref.watch(ruleViewsProvider),
        ),
      );
    });
