import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/domain/csv.dart';

import '../support/ledger.dart';
import '../support/l10n.dart';

const header = 'Tarih;Tür;Tutar;Kategori;Ödeme;Hedef;Not;Taksit';

List<String> rows(
  List<Movement> moves, {
  Map<String, String> names = const {
    'is': 'Maaş hesabı',
    'nakit': 'Nakit',
    'max': 'Maximum',
    'ali': 'Ali',
  },
  List<InstallmentPurchase> purchases = const [],
}) {
  final csv = movementsCsv(
    l10nTr,
    moves,
    names: names,
    categories: {for (final c in sampleCategories) c.id: c},
    purchases: {for (final p in purchases) p.id: p},
  );
  expect(csv, startsWith('﻿'));
  expect(csv, endsWith('\r\n'));
  final lines = csv.substring(1, csv.length - 2).split('\r\n');
  expect(lines.first, header);
  return lines.sublist(1);
}

void main() {
  test('every kind, with its two sides', () {
    expect(
      rows([
        mv(
          'a',
          amount: 125050,
          date: DateTime(2026, 10, 31),
          note: 'Migros',
          category: 'market',
          card: 'max',
        ),
        mv(
          'b',
          kind: 'income',
          amount: 4200000,
          date: DateTime(2026, 11, 1),
          category: 'maas',
          account: 'is',
        ),
        mv(
          'c',
          kind: 'transfer',
          amount: 50000,
          date: DateTime(2026, 11, 2),
          account: 'is',
          toAccount: 'nakit',
        ),
        mv(
          'd',
          kind: 'card_payment',
          amount: 5,
          date: DateTime(2026, 11, 3),
          account: 'is',
          card: 'max',
        ),
        mv(
          'e',
          kind: 'debt_payment',
          amount: 100,
          date: DateTime(2026, 11, 4),
          account: 'is',
          debt: 'ali',
        ),
      ]),
      [
        '31.10.2026;Gider;1250,50;Market;Maximum;;Migros;',
        '01.11.2026;Gelir;42000,00;Maaş;Maaş hesabı;;;',
        '02.11.2026;Aktarım;500,00;;Maaş hesabı;Nakit;;',
        '03.11.2026;Kart ödemesi;0,05;;Maaş hesabı;Maximum;;',
        '04.11.2026;Borç ödemesi;1,00;;Maaş hesabı;Ali;;',
      ],
    );
  });

  test('posted records only, by date, future installments included', () {
    final purchase = InstallmentPurchase(
      id: 'tv',
      createdAt: DateTime(2026, 11, 1),
      updatedAt: DateTime(2026, 11, 1),
      cardId: 'max',
      categoryId: 'diger',
      totalKurus: 300,
      installmentCount: 3,
      purchaseDate: DateTime(2026, 11, 1),
    );
    expect(
      rows(
        [
          mv(
            'next',
            amount: 100,
            date: DateTime(2027, 1, 25),
            category: 'diger',
            card: 'max',
            purchase: 'tv',
            installmentNo: 2,
          ),
          mv(
            'first',
            amount: 100,
            date: DateTime(2026, 12, 25),
            category: 'diger',
            card: 'max',
            purchase: 'tv',
            installmentNo: 1,
          ),
          mv('waiting', status: 'pending'),
          mv('skipped', status: 'skipped'),
          mv('gone', deletedAt: DateTime(2026, 11, 2)),
        ],
        purchases: [purchase],
      ),
      [
        '25.12.2026;Gider;1,00;Diğer;Maximum;;;1/3',
        '25.01.2027;Gider;1,00;Diğer;Maximum;;;2/3',
      ],
    );
  });

  test('a cell holding the separator, a quote or a break is quoted', () {
    for (final (note, cell) in [
      ('a;b', '"a;b"'),
      ('12" boru', '"12"" boru"'),
      ('iki\nsatır', '"iki\nsatır"'),
      ('iki\r\nsatır', '"iki\r\nsatır"'),
    ]) {
      final csv = movementsCsv(
        l10nTr,
        [mv('a', amount: 100, note: note)],
        names: const {},
        categories: const {},
        purchases: const {},
      );
      expect(csv, contains(';$cell;'), reason: note);
    }
  });

  test('text that a sheet would run as a formula is disarmed', () {
    for (final start in ['=', '+', '-', '@', '\t']) {
      expect(
        rows([mv('a', amount: 100, note: '${start}SUM(A1)')]).single,
        contains(";'${start}SUM(A1);"),
        reason: start,
      );
    }
    final named = rows(
      [mv('a', amount: 100, account: 'is')],
      names: const {'is': '=HYPERLINK("x")'},
    ).single;
    expect(named, contains(';"\'=HYPERLINK(""x"")";'));
    // Amounts stay numbers.
    expect(named, contains(';1,00;'));
  });

  test('in English: commas, points, ISO dates and English headers', () {
    final csv = movementsCsv(
      l10nEn,
      [
        mv(
          'a',
          amount: 125050,
          date: DateTime(2026, 10, 31),
          note: 'Costco, bulk',
          category: 'market',
          card: 'max',
        ),
      ],
      names: const {'max': 'Visa'},
      categories: {for (final c in sampleCategories) c.id: c},
      purchases: const {},
    );
    final lines = csv.substring(1, csv.length - 2).split('\r\n');
    expect(
      lines.first,
      'Date,Type,Amount,Category,Payment,Target,Note,Installment',
    );
    expect(lines[1], startsWith('2026-10-31,Expense,1250.50,'));
    expect(lines[1], contains('"Costco, bulk"'));
  });
}
