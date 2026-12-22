import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/app/today.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/categories_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/domain/ledger.dart';
import 'package:melfi/domain/year_month.dart';
import 'package:melfi/features/ledger/ledger_model.dart';

import '../../support/ledger.dart';
import '../../support/l10n.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const prefs = AppPrefs();
  final lookup = LedgerLookup(
    categories: {for (final c in sampleCategories) c.id: c},
    names: {
      cashAccountId: 'Nakit',
      'is': 'Maaş hesabı',
      'max': 'Maximum',
      'old': 'Eski Bonus',
    },
    purchases: {
      'p1': purchaseRow('p1', card: 'max', category: 'diger', count: 6),
    },
  );

  group('moveView', () {
    test('an expense with a note', () {
      final v = moveView(
        l10nTr,
        mv(
          'm1',
          amount: 45000,
          note: 'Migros',
          category: 'market',
          card: 'max',
        ),
        lookup,
      );
      expect(v.title, 'Migros');
      expect(v.meta, 'Market · Maximum');
      expect(v.tone, MoveTone.expense);
      expect(v.category?.id, 'market');
      expect(v.purchase, isNull);
      expect(v.amountText(prefs), '−₺450');
    });

    test('a blank note uses the category', () {
      final noNote = moveView(
        l10nTr,
        mv('m1', amount: 12000, category: 'market', card: 'max'),
        lookup,
      );
      final spaces = moveView(
        l10nTr,
        mv('m2', amount: 12000, note: '   ', category: 'market', card: 'max'),
        lookup,
      );
      expect(noNote.title, 'Market');
      expect(spaces.title, 'Market');
    });

    test('income', () {
      final v = moveView(
        l10nTr,
        mv(
          'm1',
          kind: 'income',
          amount: 4200000,
          category: 'maas',
          account: 'is',
        ),
        lookup,
      );
      expect(v.title, 'Maaş');
      expect(v.meta, 'Maaş · Maaş hesabı');
      expect(v.tone, MoveTone.income);
      expect(v.amountText(prefs), '+₺42.000');
    });

    test('an installment', () {
      final v = moveView(
        l10nTr,
        mv(
          'm1',
          amount: 1000,
          date: DateTime(2026, 11, 25),
          note: 'Laptop',
          category: 'diger',
          card: 'max',
          purchase: 'p1',
          installmentNo: 2,
        ),
        lookup,
      );
      expect(v.title, 'Laptop');
      expect(v.meta, 'Taksit 2/6 · 25 Kas ekstresi · Maximum');
      expect(v.tone, MoveTone.expense);
      expect(v.purchase?.id, 'p1');
    });

    test('a transfer', () {
      final v = moveView(
        l10nTr,
        mv(
          'm1',
          kind: 'transfer',
          amount: 50000,
          account: cashAccountId,
          toAccount: 'is',
        ),
        lookup,
      );
      expect(v.title, 'Aktarım');
      expect(v.meta, 'Nakit → Maaş hesabı');
      expect(v.tone, MoveTone.neutral);
      expect(v.amountText(prefs), '₺500');
      expect(v.amountText(prefs, forAccount: 'is'), '+₺500');
      expect(v.amountText(prefs, forAccount: cashAccountId), '−₺500');
    });

    test('an archived card keeps its name', () {
      final v = moveView(
        l10nTr,
        mv('m1', amount: 8000, note: 'Kahve', category: 'yemek', card: 'old'),
        lookup,
      );
      expect(v.meta, 'Yemek · Eski Bonus');
    });

    test('card payment, debt payment and unknown names', () {
      final cardPay = moveView(
        l10nTr,
        mv(
          'm1',
          kind: 'card_payment',
          amount: 20000,
          account: 'is',
          card: 'max',
        ),
        lookup,
      );
      expect(cardPay.title, 'Kart ödemesi');
      expect(cardPay.meta, 'Maaş hesabı → Maximum');
      expect(cardPay.tone, MoveTone.neutral);
      expect(cardPay.amountText(prefs), '₺200');

      final debtPay = moveView(
        l10nTr,
        mv(
          'm2',
          kind: 'debt_payment',
          amount: 15000,
          account: 'is',
          debt: 'd1',
        ),
        lookup,
      );
      expect(debtPay.title, 'Borç ödemesi');
      expect(debtPay.meta, 'Maaş hesabı → —');
      expect(debtPay.tone, MoveTone.neutral);

      final unknown = moveView(
        l10nTr,
        mv('m3', amount: 500, category: 'missing', card: 'missing-card'),
        lookup,
      );
      expect(unknown.title, '—');
      expect(unknown.meta, '— · —');
    });
  });

  group('buildMonth', () {
    test('buildMonth drops what is not shown yet and sorts newest first', () {
      final today = DateTime(2026, 11, 20);
      final older = mv(
        'm1',
        amount: 10000,
        date: DateTime(2026, 11, 5),
        category: 'market',
        card: 'max',
      );
      final newer = mv(
        'm2',
        amount: 25000,
        date: DateTime(2026, 11, 18),
        category: 'yemek',
        card: 'max',
      );
      final sameDayLater = mv(
        'm3',
        amount: 5000,
        date: DateTime(2026, 11, 18),
        created: DateTime(2026, 11, 18, 12),
        category: 'ulasim',
        card: 'max',
      );
      final futureSingle = mv(
        'm4',
        amount: 99900,
        date: DateTime(2026, 11, 25),
        category: 'market',
        card: 'max',
      );
      final thisMonthInstallment = mv(
        'm5',
        amount: 1000,
        date: DateTime(2026, 11, 25),
        category: 'diger',
        card: 'max',
        purchase: 'p1',
        installmentNo: 1,
      );
      final pending = mv(
        'm6',
        amount: 8000,
        date: DateTime(2026, 11, 10),
        status: 'pending',
        category: 'market',
        card: 'max',
      );

      final ledger = buildMonth(
        l10n: l10nTr,
        month: YearMonth(2026, 11),
        moves: [
          older,
          futureSingle,
          pending,
          newer,
          sameDayLater,
          thisMonthInstallment,
        ],
        lookup: lookup,
        today: today,
      );

      expect(ledger.moves.map((v) => v.move.id).toList(), [
        'm5',
        'm3',
        'm2',
        'm1',
      ]);
      expect(ledger.totals.expense, 41000);
      expect(ledger.daily.length, 30);
      expect(ledger.daily[17], 30000);
      expect(ledger.daily[24], 1000);
    });
  });

  group('same-day comparison', () {
    MonthLedger month(
      YearMonth m, {
      required DateTime today,
      List<Movement> moves = const [],
      List<Movement> previous = const [],
    }) => buildMonth(
      l10n: l10nTr,
      month: m,
      moves: moves,
      previousMoves: previous,
      lookup: lookup,
      today: today,
    );

    final october = [
      mv('o1', kind: 'income', amount: 4200000, date: DateTime(2026, 10, 1)),
      mv('o2', amount: 300000, date: DateTime(2026, 10, 28)),
      mv('o3', amount: 700000, date: DateTime(2026, 10, 29)),
      mv('o4', amount: 100000, date: DateTime(2026, 10, 31)),
    ];

    test('an installment counts from the 1st in both months', () {
      Movement installment(String id, DateTime date) => mv(
        id,
        amount: 150000,
        date: date,
        card: 'max',
        purchase: 'p1',
        installmentNo: 1,
      );
      final nov = month(
        YearMonth(2026, 11),
        today: DateTime(2026, 11, 3, 10),
        moves: [installment('n', DateTime(2026, 11, 25))],
        previous: [installment('o', DateTime(2026, 10, 25))],
      );
      expect(nov.totals.left, -150000);
      expect(nov.compare!.previous.left, -150000);
      // The line ends where the figure above it stands.
      expect(nov.cumulative.last, nov.totals.left);
      expect(nov.previousCumulative[2], -150000);
    });

    test(
      'the current month compares with the same day of the previous one',
      () {
        final nov = month(
          YearMonth(2026, 11),
          today: DateTime(2026, 11, 28),
          previous: october,
        );
        expect(nov.compare!.day, 28);
        expect(nov.compare!.month, YearMonth(2026, 10));
        expect(nov.compare!.previous.income, 4200000);
        expect(nov.compare!.previous.expense, 300000);
        expect(compareLabel(l10nTr, nov.compare!), "Ekim'in 28'ine göre");
      },
    );

    test('the 31st compares with the whole of a 30-day month', () {
      final november = [mv('n1', amount: 1000, date: DateTime(2026, 11, 30))];
      final dec = month(
        YearMonth(2026, 12),
        today: DateTime(2026, 12, 31),
        previous: november,
      );
      expect(dec.compare!.day, 30);
      expect(dec.compare!.previous.expense, 1000);
      expect(dec.cumulative.length, 31);
    });

    test('the first day of the month', () {
      final nov = month(
        YearMonth(2026, 11),
        today: DateTime(2026, 11, 1),
        previous: october,
      );
      expect(nov.compare!.day, 1);
      expect(nov.compare!.previous.income, 4200000);
      expect(nov.cumulative.length, 1);
      expect(nov.previousCumulative.length, 31);
    });

    test('a past month compares with the whole previous month', () {
      final nov = month(
        YearMonth(2026, 11),
        today: DateTime(2026, 12, 5),
        previous: october,
      );
      expect(nov.compare!.day, isNull);
      expect(nov.compare!.previous.expense, 1100000);
      expect(compareLabel(l10nTr, nov.compare!), "Ekim'e göre");
      expect(nov.cumulative.length, 30);
    });

    test('no comparison without previous records', () {
      final nov = month(YearMonth(2026, 11), today: DateTime(2026, 11, 28));
      expect(nov.compare, isNull);
      expect(nov.previousCumulative, everyElement(0));
    });

    test('previous records not shown yet do not count', () {
      final nov = month(
        YearMonth(2026, 11),
        today: DateTime(2026, 11, 28),
        previous: [
          mv('p', amount: 5000, date: DateTime(2026, 10, 3), status: 'pending'),
        ],
      );
      expect(nov.compare, isNull);
    });

    test('cumulative stops today in the current month', () {
      final nov = month(
        YearMonth(2026, 11),
        today: DateTime(2026, 11, 3),
        moves: [
          mv('i', kind: 'income', amount: 10000, date: DateTime(2026, 11, 1)),
          mv('e', amount: 3000, date: DateTime(2026, 11, 2)),
        ],
        previous: october,
      );
      expect(nov.cumulative, [10000, 7000, 7000]);
      expect(nov.previousCumulative[0], 4200000);
      expect(nov.previousCumulative[27], 3900000);
      expect(nov.previousCumulative.last, 3100000);
    });
  });

  group('ongoingPurchases', () {
    List<Movement> sixFrom(String purchaseId, DateTime firstCut) => [
      for (var i = 0; i < 6; i++)
        mv(
          '$purchaseId-${i + 1}',
          amount: 1000,
          date: DateTime(firstCut.year, firstCut.month + i, firstCut.day),
          card: 'max',
          category: 'diger',
          purchase: purchaseId,
          installmentNo: i + 1,
        ),
    ];

    test('ongoing', () {
      final pNov = purchaseRow('p-nov', total: 6000, count: 6);
      final instNov = sixFrom('p-nov', DateTime(2026, 11, 25));

      final nov = ongoingPurchases('max', [pNov], instNov, ledgerToday);
      expect(nov, hasLength(1));
      expect(nov.first.shown, 1);
      expect(nov.first.perKurus, 1000);
      expect(nov.first.leftKurus, 5000);
      expect(nov.first.firstCut, DateTime(2026, 11, 25));

      final pDec = purchaseRow('p-dec', total: 6000, count: 6);
      final instDec = sixFrom('p-dec', DateTime(2026, 12, 25));
      final dec = ongoingPurchases('max', [pDec], instDec, ledgerToday);
      expect(dec, hasLength(1));
      expect(dec.first.shown, 0);
      expect(dec.first.leftKurus, 6000);
      expect(dec.first.firstCut, DateTime(2026, 12, 25));

      // All six shown by April 2027 → not listed.
      expect(
        ongoingPurchases('max', [pNov], instNov, DateTime(2027, 4, 1)),
        isEmpty,
      );

      // Different card → not listed.
      expect(ongoingPurchases('other', [pNov], instNov, ledgerToday), isEmpty);
    });

    test(
      'perKurus is the last installment amount when split has remainder',
      () {
        final p = purchaseRow('p-rem', total: 1000, count: 3);
        final inst = [
          mv(
            'r1',
            amount: 334,
            date: DateTime(2026, 11, 25),
            card: 'max',
            purchase: 'p-rem',
            installmentNo: 1,
          ),
          mv(
            'r2',
            amount: 333,
            date: DateTime(2026, 12, 25),
            card: 'max',
            purchase: 'p-rem',
            installmentNo: 2,
          ),
          mv(
            'r3',
            amount: 333,
            date: DateTime(2027, 1, 25),
            card: 'max',
            purchase: 'p-rem',
            installmentNo: 3,
          ),
        ];
        final res = ongoingPurchases('max', [p], inst, ledgerToday);
        expect(res.single.perKurus, 333);
        expect(res.single.leftKurus, 666);
      },
    );
  });

  group('month selection and range providers', () {
    test('the viewed month follows the day', () {
      var now = DateTime(2026, 11, 30, 23, 59);
      final container = ProviderContainer(
        overrides: ledgerOverrides(clock: () => now),
      );
      addTearDown(container.dispose);

      expect(container.read(viewedMonthProvider).title(l10nTr), 'Kasım 2026');

      now = DateTime(2026, 12, 1, 0, 1);
      container.invalidate(todayProvider);
      expect(container.read(viewedMonthProvider).title(l10nTr), 'Aralık 2026');
    });

    test('a picked month stays', () async {
      var now = DateTime(2026, 11, 30, 23, 59);
      final fake = FakeMoves(
        totals: {YearMonth(2026, 10): const MonthTotals(income: 100000)},
      );
      final container = ProviderContainer(
        overrides: ledgerOverrides(clock: () => now, moves: fake),
      );
      addTearDown(container.dispose);

      container.listen(monthTotalsProvider, (_, _) {});
      await container.read(monthTotalsProvider.future);
      container.read(selectedMonthProvider.notifier).show(YearMonth(2026, 10));
      expect(container.read(viewedMonthProvider), YearMonth(2026, 10));

      now = DateTime(2026, 12, 1, 0, 1);
      container.invalidate(todayProvider);
      expect(container.read(viewedMonthProvider), YearMonth(2026, 10));
    });

    test('show clamps to the range and stores null for this month', () async {
      final fake = FakeMoves(
        totals: {YearMonth(2026, 10): const MonthTotals(expense: 5000)},
      );
      final container = ProviderContainer(
        overrides: ledgerOverrides(moves: fake),
      );
      addTearDown(container.dispose);

      container.listen(monthTotalsProvider, (_, _) {});
      await container.read(monthTotalsProvider.future);
      final notifier = container.read(selectedMonthProvider.notifier);

      notifier.show(YearMonth(2025, 1));
      expect(container.read(selectedMonthProvider), YearMonth(2026, 10));

      notifier.show(YearMonth(2027, 5));
      expect(container.read(selectedMonthProvider), isNull);

      notifier.show(YearMonth(2026, 10));
      expect(container.read(selectedMonthProvider), YearMonth(2026, 10));

      notifier.show(YearMonth(2026, 11));
      expect(container.read(selectedMonthProvider), isNull);

      notifier.step(-1);
      expect(container.read(selectedMonthProvider), YearMonth(2026, 10));

      notifier.step(1);
      expect(container.read(selectedMonthProvider), isNull);

      notifier.step(-1);
      notifier.thisMonth();
      expect(container.read(selectedMonthProvider), isNull);
    });

    test('the range starts at the first month with totals', () async {
      final fake = FakeMoves(totals: const {});
      final container = ProviderContainer(
        overrides: ledgerOverrides(moves: fake),
      );
      addTearDown(container.dispose);

      container.listen(monthRangeProvider, (_, _) {});
      await container.read(monthTotalsProvider.future);
      expect(container.read(monthRangeProvider), (
        first: YearMonth(2026, 11),
        last: YearMonth(2026, 11),
      ));

      fake.setTotals({
        YearMonth(2026, 8): const MonthTotals(expense: 1000),
        YearMonth(2026, 10): const MonthTotals(income: 2000),
      });
      await Future<void>.delayed(Duration.zero);
      expect(container.read(monthRangeProvider), (
        first: YearMonth(2026, 8),
        last: YearMonth(2026, 11),
      ));
    });
  });

  group('ledger providers and test fakes', () {
    test('monthLedgerProvider and ongoingProvider stream from fakes', () async {
      final p = purchaseRow('p1', card: 'max', total: 2000, count: 2);
      final fake = FakeMoves(
        moves: [
          mv(
            'm1',
            amount: 45000,
            note: 'Migros',
            category: 'market',
            card: 'max',
          ),
          mv(
            'i1',
            amount: 1000,
            date: DateTime(2026, 11, 25),
            card: 'max',
            category: 'diger',
            purchase: 'p1',
            installmentNo: 1,
          ),
          mv(
            'i2',
            amount: 1000,
            date: DateTime(2026, 12, 25),
            card: 'max',
            category: 'diger',
            purchase: 'p1',
            installmentNo: 2,
          ),
        ],
        purchases: [p],
      );
      final container = ProviderContainer(
        overrides: ledgerOverrides(moves: fake),
      );
      addTearDown(container.dispose);

      container.listen(monthLedgerProvider(YearMonth(2026, 11)), (_, _) {});
      container.listen(ongoingProvider('max'), (_, _) {});
      container.listen(allMovesProvider, (_, _) {});
      container.listen(moveProvider('m1'), (_, _) {});
      container.listen(monthTotalsProvider, (_, _) {});
      await container.read(categoriesProvider.future);
      await container.read(namesProvider.future);
      await container.read(purchasesProvider.future);
      await container.read(monthTotalsProvider.future);
      await container.read(monthMovesProvider(YearMonth(2026, 11)).future);
      await container.read(installmentMovesProvider.future);
      expect(await container.read(allMovesProvider.future), hasLength(3));
      expect((await container.read(moveProvider('m1').future))?.note, 'Migros');

      final ledger = container
          .read(monthLedgerProvider(YearMonth(2026, 11)))
          .requireValue;
      expect(ledger.moves, hasLength(2));
      expect(ledger.totals.expense, 46000);

      final ongoing = container.read(ongoingProvider('max')).requireValue;
      expect(ongoing, hasLength(1));
      expect(ongoing.first.shown, 1);
      expect(ongoing.first.leftKurus, 1000);
    });

    test('FakeMoves and FakeCategories log exact call strings', () async {
      final moves = FakeMoves();
      final r1 = await moves.add(
        EntryDraft(
          kind: EntryKind.expense,
          amountKurus: 45000,
          date: DateTime(2026, 11, 30),
          note: 'Migros',
          categoryId: 'market',
          payment: const PaymentRef(PaymentKind.card, 'max'),
        ),
      );
      expect(r1, const MoveRef('new'));
      final r2 = await moves.add(
        EntryDraft(
          kind: EntryKind.expense,
          amountKurus: 60000,
          date: DateTime(2026, 11, 30),
          note: '   ',
          categoryId: 'diger',
          payment: const PaymentRef(PaymentKind.card, 'max'),
          installments: 6,
        ),
      );
      expect(r2, const PurchaseRef('new'));
      await moves.add(
        TransferDraft(
          fromId: 'is',
          toId: cashAccountId,
          amountKurus: 50000,
          date: DateTime(2026, 11, 30),
        ),
      );
      final edit = await moves.replace(
        const MoveRef('m1'),
        EntryDraft(
          kind: EntryKind.expense,
          amountKurus: 45000,
          date: DateTime(2026, 11, 30),
          note: 'Migros',
          categoryId: 'market',
          payment: const PaymentRef(PaymentKind.card, 'max'),
        ),
      );
      expect(edit.current, const MoveRef('m1'));
      await moves.remove(const PurchaseRef('p1'));
      await moves.restore(const MoveRef('m1'));
      await moves.undoReplace(edit);

      expect(moves.calls, [
        'add expense 45000 2026-11-30 Migros market card:max 1',
        'add expense 60000 2026-11-30 - diger card:max 6',
        'add transfer is→$cashAccountId 50000 2026-11-30',
        'replace move:m1 expense 45000 2026-11-30 Migros market card:max 1',
        'remove purchase:p1',
        'restore move:m1',
        'undoReplace move:m1 move:m1',
      ]);

      final cats = FakeCategories(duplicates: {'Market'});
      expect(
        await cats.add(
          kind: 'expense',
          name: 'Kahve',
          icon: 'coffee',
          color: 0xFF2D5BE3,
          keywords: ['starbucks', 'kahve'],
        ),
        'new',
      );
      await cats.update(
        'yemek',
        name: 'Yemek',
        icon: 'utensils',
        color: null,
        keywords: ['lokanta'],
        monthlyLimitKurus: null,
      );
      await cats.restore(sampleCategories.first);
      final removed = await cats.delete('yemek');
      await cats.undoDelete(removed);
      await expectLater(
        cats.add(kind: 'expense', name: 'market', icon: 'tag'),
        throwsA(isA<DuplicateCategoryName>()),
      );
      expect(cats.calls, [
        'add expense|Kahve|coffee|4281162723|starbucks,kahve',
        'update yemek|Yemek|utensils|null|lokanta',
        'restore market',
        'delete yemek',
        'undoDelete yemek',
      ]);
    });
  });
}
