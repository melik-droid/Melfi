import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/domain/ledger.dart';
import 'package:melfi/domain/year_month.dart';

final today = DateTime(2026, 11, 30);
final entered = DateTime(2026, 11, 1, 9);

var _n = 0;
Movement mv(
  String kind,
  int amount, {
  DateTime? date,
  DateTime? createdAt,
  String? id,
  String status = 'posted',
  DateTime? deletedAt,
  String? purchase,
}) => Movement(
  id: id ?? 'm${_n++}',
  createdAt: createdAt ?? entered,
  updatedAt: createdAt ?? entered,
  deletedAt: deletedAt,
  kind: kind,
  amountKurus: amount,
  date: date ?? DateTime(2026, 11, 10),
  purchaseId: purchase,
  installmentNo: purchase == null ? null : 1,
  status: status,
  generated: false,
);

Category cat(
  String name, {
  List<String> keywords = const [],
  bool fallback = false,
  int order = 0,
  DateTime? createdAt,
  String? id,
}) => Category(
  id: id ?? name,
  createdAt: createdAt ?? entered,
  updatedAt: createdAt ?? entered,
  name: name,
  nameKey: name.toLowerCase(),
  kind: 'expense',
  icon: 'tag',
  keywords: keywords,
  isFallback: fallback,
  sortOrder: order,
);

void main() {
  group('isShown', () {
    test('posted, live, today or earlier', () {
      expect(
        isShown(mv('expense', 1, date: DateTime(2026, 11, 30)), today),
        true,
      );
      expect(
        isShown(mv('expense', 1, date: DateTime(2026, 12, 1)), today),
        false,
      );
      expect(isShown(mv('expense', 1, status: 'pending'), today), false);
      expect(isShown(mv('expense', 1, status: 'skipped'), today), false);
      expect(isShown(mv('expense', 1, deletedAt: entered), today), false);
    });

    test('an installment shows once its month has started', () {
      final dec = mv('expense', 1, date: DateTime(2026, 12, 25), purchase: 'p');
      expect(isShown(dec, today), false);
      expect(isShown(dec, DateTime(2026, 12, 1)), true);
      final nov = mv('expense', 1, date: DateTime(2026, 11, 25), purchase: 'p');
      expect(isShown(nov, DateTime(2026, 11, 10)), true);
    });

    test('an installment still obeys status and deletion', () {
      final date = DateTime(2026, 11, 25);
      expect(
        isShown(
          mv('expense', 1, date: date, purchase: 'p', deletedAt: entered),
          today,
        ),
        false,
      );
      expect(
        isShown(
          mv('expense', 1, date: date, purchase: 'p', status: 'pending'),
          today,
        ),
        false,
      );
    });
  });

  test('totals count income and expense only', () {
    final totals = totalsOf([
      mv('income', 50000),
      mv('expense', 20000),
      mv('expense', 1000, purchase: 'p'),
      mv('transfer', 9000),
      mv('card_payment', 4000),
      mv('debt_payment', 700),
    ]);
    expect(totals.income, 50000);
    expect(totals.expense, 21000);
    expect(totals.left, 29000);
    expect(const MonthTotals().left, 0);
  });

  test('daily expense per day', () {
    final days = dailyExpense([
      mv('expense', 1000, date: DateTime(2026, 11, 3)),
      mv('expense', 2000, date: DateTime(2026, 11, 30)),
      mv('expense', 500, date: DateTime(2026, 11, 30)),
      mv('income', 7000, date: DateTime(2026, 11, 3)),
      mv('expense', 9999, date: DateTime(2026, 10, 3)),
    ], YearMonth(2026, 11));
    expect(days.length, 30);
    expect(days[2], 1000);
    expect(days[29], 2500);
    expect(days.reduce((a, b) => a + b), 3500);
  });

  test('income by day', () {
    final days = dailyIncome([
      mv('income', 7000, date: DateTime(2026, 11, 3)),
      mv('income', 1000, date: DateTime(2026, 11, 3)),
      mv('expense', 500, date: DateTime(2026, 11, 3)),
      mv('income', 9999, date: DateTime(2026, 10, 3)),
    ], YearMonth(2026, 11));
    expect(days.length, 30);
    expect(days[2], 8000);
    expect(days.reduce((a, b) => a + b), 8000);
  });

  test('cumulative net runs income minus expense and stops at days', () {
    expect(cumulativeNet([100, 0, 50, 0], [0, 30, 0, 80]), [100, 70, 120, 40]);
    expect(cumulativeNet([100, 0, 50, 0], [0, 30, 0, 80], days: 2), [100, 70]);
    expect(cumulativeNet(const [], const []), isEmpty);
  });

  test('totals up to a day leave later days out', () {
    final totals = totalsUpTo([
      mv('income', 7000, date: DateTime(2026, 10, 1)),
      mv('expense', 1000, date: DateTime(2026, 10, 28)),
      mv('expense', 2000, date: DateTime(2026, 10, 29)),
    ], 28);
    expect(totals.income, 7000);
    expect(totals.expense, 1000);
  });

  test('moves sort newest first by date then entry time', () {
    final a = mv(
      'expense',
      1,
      id: 'a',
      date: DateTime(2026, 11, 10),
      createdAt: DateTime(2026, 11, 10, 9),
    );
    final b = mv(
      'expense',
      1,
      id: 'b',
      date: DateTime(2026, 11, 10),
      createdAt: DateTime(2026, 11, 10, 12),
    );
    final c = mv(
      'expense',
      1,
      id: 'c',
      date: DateTime(2026, 11, 12),
      createdAt: DateTime(2026, 11, 1),
    );
    final d = mv(
      'expense',
      1,
      id: 'd',
      date: DateTime(2026, 11, 10),
      createdAt: DateTime(2026, 11, 10, 12),
    );
    final sorted = [a, b, c, d]..sort(compareMoves);
    expect(sorted.map((m) => m.id), ['c', 'd', 'b', 'a']);
  });

  test('categories: Diğer last, then sort order', () {
    final other = cat('Diğer', fallback: true, order: 0);
    final market = cat('Market', order: 2);
    final food = cat('Yemek', order: 1);
    final sorted = [other, market, food]..sort(compareCategories);
    expect(sorted.map((c) => c.name), ['Yemek', 'Market', 'Diğer']);
  });

  test('categories with equal order go by creation then id', () {
    final early = cat('B', createdAt: DateTime(2026, 11, 1));
    final late = cat('A', createdAt: DateTime(2026, 11, 2));
    final twin = cat('C', createdAt: DateTime(2026, 11, 2));
    final sorted = [twin, late, early]..sort(compareCategories);
    expect(sorted.map((c) => c.name), ['B', 'A', 'C']);
  });

  group('guessCategory', () {
    final cats = [
      cat('Market', keywords: ['migros', 'market']),
      cat('Yemek', keywords: ['kahve']),
      cat('Ulaşım', keywords: ['shell']),
      cat('Toptan', keywords: ['süpermarket']),
      cat('Şehir', keywords: ['istanbul']),
      cat('Boş'),
    ];

    test('matches a keyword inside the note', () {
      expect(guessCategory('Migros alışveriş', cats)?.name, 'Market');
      expect(guessCategory('KAHVE', cats)?.name, 'Yemek');
      expect(guessCategory('İSTANBUL', cats)?.name, 'Şehir');
    });

    test('the longest keyword wins, a tie goes to the earlier category', () {
      expect(guessCategory('süpermarket', cats)?.name, 'Toptan');
      expect(guessCategory('kahve shell', cats)?.name, 'Yemek');
    });

    test('no match gives null', () {
      expect(guessCategory('şelale', cats), isNull);
      expect(guessCategory('', cats), isNull);
      expect(guessCategory('boş', cats), isNull);
      expect(
        guessCategory('x', [
          cat('E', keywords: ['']),
        ]),
        isNull,
      );
    });
  });
}
