import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/features/ledger/ledger_model.dart';
import 'package:melfi/features/moves/move_groups.dart';

import '../../support/ledger.dart';
import '../../support/l10n.dart';

void main() {
  final lookup = LedgerLookup(
    categories: {for (final c in sampleCategories) c.id: c},
    names: {cashAccountId: 'Nakit', 'is': 'İş Bankası', 'max': 'Maximum'},
    purchases: const {},
  );

  MoveView view(
    String id, {
    String kind = 'expense',
    int amount = 10000,
    DateTime? date,
    String? note,
    String? category,
    String? account,
    String? card,
    String? toAccount,
    DateTime? created,
  }) => moveView(
    l10nTr,
    mv(
      id,
      kind: kind,
      amount: amount,
      date: date,
      note: note,
      category: category,
      account: account,
      card: card,
      toAccount: toAccount,
      created: created,
    ),
    lookup,
  );

  test('days newest first with expense totals', () {
    final today = DateTime(2026, 11, 30);
    final items = [
      view(
        'old',
        amount: 20000,
        date: DateTime(2026, 11, 25),
        note: 'Eski',
        category: 'market',
        card: 'max',
      ),
      view(
        'today-exp-1',
        amount: 30000,
        date: today,
        note: 'Migros',
        category: 'market',
        card: 'max',
        created: DateTime(2026, 11, 30, 9),
      ),
      view(
        'today-inc',
        kind: 'income',
        amount: 4200000,
        date: today,
        category: 'maas',
        account: 'is',
        created: DateTime(2026, 11, 30, 10),
      ),
      view(
        'today-tr',
        kind: 'transfer',
        amount: 50000,
        date: today,
        account: 'is',
        toAccount: cashAccountId,
        created: DateTime(2026, 11, 30, 11),
      ),
      view(
        'today-exp-2',
        amount: 15000,
        date: today,
        note: 'Kahve',
        category: 'yemek',
        account: cashAccountId,
        created: DateTime(2026, 11, 30, 12),
      ),
      view(
        'yesterday-inc',
        kind: 'income',
        amount: 100000,
        date: DateTime(2026, 11, 29),
        category: 'ekis',
        account: 'is',
      ),
    ];

    final groups = groupByDay(l10nTr, items, today);
    expect(groups.map((g) => g.label).toList(), [
      'Bugün · 30 Kasım',
      'Dün · 29 Kasım',
      '25 Kasım',
    ]);
    expect(groups[0].expenseKurus, 45000);
    expect(groups[0].items.map((v) => v.move.id).toList(), [
      'today-exp-2',
      'today-tr',
      'today-inc',
      'today-exp-1',
    ]);
    expect(groups[1].expenseKurus, 0);
    expect(groups[2].expenseKurus, 20000);
    expect(groupByDay(l10nTr, const [], today), isEmpty);
  });

  test('months for all time', () {
    final items = [
      view(
        'oct-1',
        amount: 120000,
        date: DateTime(2026, 10, 5),
        note: 'Kira',
        category: 'diger',
        account: 'is',
      ),
      view(
        'nov-1',
        amount: 45000,
        date: DateTime(2026, 11, 30),
        note: 'Migros',
        category: 'market',
        card: 'max',
      ),
      view(
        'oct-inc',
        kind: 'income',
        amount: 4200000,
        date: DateTime(2026, 10, 1),
        category: 'maas',
        account: 'is',
      ),
      view(
        'dec-prev',
        amount: 8000,
        date: DateTime(2025, 12, 20),
        note: 'Kahve',
        category: 'yemek',
        account: cashAccountId,
      ),
    ];

    final groups = groupByMonth(l10nTr, items);
    expect(groups.map((g) => g.label).toList(), [
      'Kasım 2026',
      'Ekim 2026',
      'Aralık 2025',
    ]);
    expect(groups[0].expenseKurus, 45000);
    expect(groups[1].expenseKurus, 120000);
    expect(groups[1].items.map((v) => v.move.id).toList(), [
      'oct-1',
      'oct-inc',
    ]);
    expect(groups[2].expenseKurus, 8000);
    expect(groupByMonth(l10nTr, const []), isEmpty);
  });

  test('search matches note, category and payment, Turkish case', () {
    final cardExpense = view(
      'm1',
      amount: 45000,
      note: 'Migros',
      category: 'market',
      card: 'max',
    );
    final bankIncome = view(
      'm2',
      kind: 'income',
      amount: 4200000,
      category: 'maas',
      account: 'is',
    );
    final transfer = view(
      'm3',
      kind: 'transfer',
      amount: 50000,
      account: 'is',
      toAccount: cashAccountId,
    );

    // Note, category and payment name with Turkish case folding.
    expect(matchesQuery(cardExpense, 'migros', lookup), isTrue);
    expect(matchesQuery(cardExpense, 'MİGROS', lookup), isTrue);
    expect(matchesQuery(cardExpense, 'MARKET', lookup), isTrue);
    expect(matchesQuery(cardExpense, 'maxi', lookup), isTrue);
    expect(matchesQuery(cardExpense, '  maxi  ', lookup), isTrue);
    expect(matchesQuery(cardExpense, 'iş', lookup), isFalse);

    expect(matchesQuery(bankIncome, 'iş', lookup), isTrue);
    expect(matchesQuery(bankIncome, 'İŞ', lookup), isTrue);
    expect(matchesQuery(bankIncome, 'MAAŞ', lookup), isTrue);
    expect(matchesQuery(bankIncome, 'maxi', lookup), isFalse);

    // Transfer matches both source and destination accounts.
    expect(matchesQuery(transfer, 'iş', lookup), isTrue);
    expect(matchesQuery(transfer, 'nakit', lookup), isTrue);
    expect(matchesQuery(transfer, 'aktarım', lookup), isTrue);

    // Empty/whitespace query matches everything.
    expect(matchesQuery(cardExpense, '', lookup), isTrue);
    expect(matchesQuery(cardExpense, '   ', lookup), isTrue);
  });
}
