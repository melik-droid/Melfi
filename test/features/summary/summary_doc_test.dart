import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/domain/recurrence.dart';
import 'package:melfi/domain/year_month.dart';
import 'package:melfi/features/summary/summary_doc.dart';

import '../../support/ledger.dart';
import '../../support/summary.dart';
import '../../support/l10n.dart';

/// The lines under the heading that starts with [title], up to the next one.
List<String> section(String doc, String title) {
  final lines = doc.split('\n');
  final start = lines.indexWhere((l) => l.startsWith('## $title'));
  if (start < 0) return const [];
  return [
    for (final l
        in lines.skip(start + 1).takeWhile((l) => !l.startsWith('## ')))
      if (l.isNotEmpty) l,
  ];
}

List<String> headings(String doc) => [
  for (final l in doc.split('\n'))
    if (l.startsWith('#')) l,
];

String build({
  SummaryOptions options = const SummaryOptions(),
  SummaryNames names = const SummaryNames(),
  YearMonth? month,
}) => buildSummary(l10nTr, summaryData(n: names, month: month), options);

void main() {
  test('the title, the rules and the sections in order', () {
    final doc = build();
    expect(doc.split('\n').take(4), [
      '# Melfi · Kasım 2026 özeti',
      '',
      'Kişisel gelir-gider kayıtlarım. Tutarlar Türk lirası. '
          'Veriler 30 Kasım 2026 itibarıyla.',
      'Kart ve borç ödemeleri ile hesaplar arası aktarımlar gider sayılmaz. '
          'Taksit, yansıdığı ekstrenin ayında giderdir.',
    ]);
    expect(headings(doc), [
      '# Melfi · Kasım 2026 özeti',
      '## Genel',
      '## Kategorilere göre gider',
      '## En büyük 5 gider',
      '## Tekrarlayan gelir ve giderler (güncel, 30 Kasım 2026)',
      '## Hesaplar ve bakiyeler (güncel, 30 Kasım 2026)',
      '## Kartlar (güncel, 30 Kasım 2026)',
      '## Krediler ve borçlar (güncel, 30 Kasım 2026)',
      '## Son aylar',
      '## Bu ayın hareketleri',
      '## Senden istediğim',
    ]);
    expect(
      doc.split('\n').last,
      'Eksik bilgi varsa tahmin yürütme, önce bana sor.',
    );
  });

  test('the general figures against the month before', () {
    expect(section(build(), 'Genel'), [
      '|  | Bu ay | Önceki ay | Fark |',
      '|---|---|---|---|',
      '| Gelir | ₺42.000 | ₺40.000 | +₺2.000 |',
      '| Gider | ₺6.400,50 | ₺1.000 | +₺5.400,50 |',
      '| Kalan | ₺35.599,50 | ₺39.000 | −₺3.400,50 |',
      '| Tasarruf oranı | %85 | %98 |  |',
    ]);
  });

  test('categories by spending, with last month and the limit', () {
    expect(section(build(), 'Kategorilere göre gider'), [
      '| Kategori | Tutar | Pay | Önceki ay | Bütçe |',
      '|---|---|---|---|---|',
      '| Diğer | ₺4.450 | %70 | — | — |',
      '| Market | ₺1.500,50 | %23 | ₺1.000 | ₺1.000 (aşıldı) |',
      '| Yemek | ₺450 | %7 | — | ₺1.000 |',
    ]);
  });

  test('the five largest expenses', () {
    expect(section(build(), 'En büyük 5 gider'), [
      '1. Araba kredisi (Diğer): ₺3.450',
      '2. Migros (Market): ₺1.500,50',
      '3. Televizyon (Diğer): ₺1.000',
      '4. Kahve (Yemek): ₺450',
    ]);
    final many = buildSummary(
      l10nTr,
      summaryData(
        moves: [
          for (var i = 1; i <= 7; i++)
            mv(
              'e$i',
              amount: i * 100,
              date: DateTime(2026, 11, i),
              note: 'Kayıt $i',
              category: 'market',
              account: 'is',
            ),
        ],
      ),
      const SummaryOptions(),
    );
    final top = section(many, 'En büyük 5 gider');
    expect(top, hasLength(5));
    expect(top.first, '1. Kayıt 7 (Market): ₺7');
    expect(top.last, '5. Kayıt 3 (Market): ₺3');
  });

  test('running rules with their schedule', () {
    final data = summaryData();
    String every(int i) =>
        describeSchedule(l10nTr, Schedule.of(data.rules[i].rule));
    expect(section(build(), 'Tekrarlayan gelir ve giderler'), [
      '| Ad | Tür | Sıklık | Tutar |',
      '|---|---|---|---|',
      '| Netflix | Gider | ${every(0)} | ₺229,99 |',
      '| Elektrik | Gider | ${every(1)} | ₺640 (değişken) |',
      '| Araba kredisi | Gider | ${every(2)} | ₺3.450 |',
    ]);
  });

  test('accounts, cards and open debts as they are today', () {
    final doc = build();
    expect(section(doc, 'Hesaplar ve bakiyeler'), [
      '| Hesap | Bakiye | Ek hesap limiti |',
      '|---|---|---|',
      '| Nakit | ₺450 | — |',
      '| Maaş hesabı | −₺1.200 | ₺5.000 |',
    ]);
    expect(section(doc, 'Kartlar'), [
      '| Kart | Borç | Limit | Kalan limit | Son ekstre | Ekstreden kalan | '
          'Hesap kesim | Son ödeme |',
      '|---|---|---|---|---|---|---|---|',
      '| Maximum | ₺6.000 | ₺24.000 | ₺18.000 | ₺3.500 | ₺1.500 | '
          '25 Kasım 2026 | 5 Aralık 2026 |',
      '| Axess | ₺0 | ₺10.000 | ₺10.000 | — | — | '
          '25 Kasım 2026 | 5 Aralık 2026 |',
    ]);
    expect(section(doc, 'Krediler ve borçlar'), [
      '| Borç | Kalan | Aylık taksit | Kalan taksit |',
      '|---|---|---|---|',
      '| Araba kredisi | ₺51.750 | ₺3.450 | 15 |',
      '| Ali | ₺1.500 | — | — |',
    ]);
  });

  test('the months from the first record', () {
    expect(section(build(), 'Son aylar'), [
      '| Ay | Gelir | Gider | Kalan |',
      '|---|---|---|---|',
      '| Ekim 2026 | ₺40.000 | ₺1.000 | ₺39.000 |',
      '| Kasım 2026 | ₺42.000 | ₺6.400,50 | ₺35.599,50 |',
    ]);
  });

  test('at most six months, empty ones in between included', () {
    final doc = buildSummary(
      l10nTr,
      summaryData(
        moves: [
          mv('old', amount: 100, date: DateTime(2026, 1, 5)),
          mv('new', amount: 200, date: DateTime(2026, 11, 5)),
        ],
      ),
      const SummaryOptions(),
    );
    final rows = section(doc, 'Son aylar').skip(2).toList();
    expect(rows, hasLength(6));
    expect(rows.first, '| Haziran 2026 | ₺0 | ₺0 | ₺0 |');
    expect(rows.last, '| Kasım 2026 | ₺0 | ₺2 | −₺2 |');
  });

  test('the month\'s records, newest first', () {
    expect(section(build(), 'Bu ayın hareketleri'), [
      '| Gün | Açıklama | Kategori | Ödeme | Tutar |',
      '|---|---|---|---|---|',
      '| 25 | Araba kredisi | Diğer | Maaş hesabı | −₺3.450 |',
      '| 25 | Televizyon (taksit 2/6) | Diğer | Maximum | −₺1.000 |',
      '| 20 | Kahve | Yemek | Nakit | −₺450 |',
      '| 16 | Borç ödemesi | — | Maaş hesabı → Ali | ₺250 |',
      '| 15 | Kart ödemesi | — | Maaş hesabı → Maximum | ₺2.000 |',
      '| 10 | Aktarım | — | Maaş hesabı → Nakit | ₺500 |',
      '| 3 | Migros | Market | Maximum | −₺1.500,50 |',
      '| 1 | Maaş | Maaş | Maaş hesabı | +₺42.000 |',
    ]);
  });

  test('each goal asks its own questions', () {
    List<String> asks(SummaryGoal goal) =>
        section(build(options: SummaryOptions(goal: goal)), 'Senden istediğim');
    const last = 'Eksik bilgi varsa tahmin yürütme, önce bana sor.';
    expect(asks(SummaryGoal.saving), [
      '1. En çok nerede tasarruf edebilirim? Tutar vererek somut öneriler '
          'sun.',
      '2. Önceki aya göre dikkat çeken değişimleri açıkla.',
      '3. Gelecek ay için 3 küçük hedef öner.',
      last,
    ]);
    expect(asks(SummaryGoal.budget), [
      '1. Gelecek ay için kategori kategori bütçe öner ve gerekçesini yaz.',
      '2. Hangi bütçelerim gerçekçi değil?',
      last,
    ]);
    expect(asks(SummaryGoal.debt), [
      '1. Kart ve kredi borçlarımı hangi sırayla, ayda ne kadarla '
          'kapatmalıyım?',
      '2. Bu planın bütçeme etkisini göster. Varsayımlarını açıkça yaz.',
      last,
    ]);
    expect(asks(SummaryGoal.overview), ['1. Ayımı 5 maddede özetle.', last]);
  });

  test('the extra note comes before the closing line', () {
    final doc = build(
      options: const SummaryOptions(note: '  Tatil planım var.  '),
    );
    expect(
      section(doc, 'Senden istediğim'),
      containsAllInOrder([
        'Ek notum: Tatil planım var.',
        'Eksik bilgi varsa tahmin yürütme, önce bana sor.',
      ]),
    );
    expect(build(), isNot(contains('Ek notum')));
  });

  for (final (name, options, gone) in [
    ('moves', const SummaryOptions(moves: false), ['Bu ayın hareketleri']),
    (
      'accounts',
      const SummaryOptions(accounts: false),
      ['Hesaplar ve bakiyeler'],
    ),
    (
      'cards',
      const SummaryOptions(cards: false),
      ['Kartlar', 'Krediler ve borçlar'],
    ),
    (
      'recurring',
      const SummaryOptions(recurring: false),
      ['Tekrarlayan gelir ve giderler'],
    ),
  ]) {
    test('switching $name off removes only its sections', () {
      final all = headings(build());
      expect(headings(build(options: options)), [
        for (final h in all)
          if (!gone.any((g) => h.startsWith('## $g'))) h,
      ]);
    });
  }

  test('the first month has nothing to compare with', () {
    final doc = build(month: YearMonth(2026, 10));
    expect(doc, isNot(contains('itibarıyla')));
    expect(doc, startsWith('# Melfi · Ekim 2026 özeti'));
    expect(section(doc, 'Genel').skip(2), [
      '| Gelir | ₺40.000 | — | — |',
      '| Gider | ₺1.000 | — | — |',
      '| Kalan | ₺39.000 | — | — |',
      '| Tasarruf oranı | %98 | — |  |',
    ]);
    expect(section(doc, 'Son aylar').skip(2), [
      '| Ekim 2026 | ₺40.000 | ₺1.000 | ₺39.000 |',
    ]);
    // Present-state sections still say which day they describe.
    expect(doc, contains('## Kartlar (güncel, 30 Kasım 2026)'));
  });

  test('a month with nothing says so', () {
    final doc = build(month: YearMonth(2026, 9));
    for (final title in [
      'Kategorilere göre gider',
      'En büyük 5 gider',
      'Son aylar',
      'Bu ayın hareketleri',
    ]) {
      expect(section(doc, title), ['Kayıt yok.'], reason: title);
    }
    expect(section(doc, 'Genel'), contains('| Tasarruf oranı | — | — |  |'));
  });

  test('rounding to the nearest ₺100, away from zero', () {
    final doc = buildSummary(
      l10nTr,
      summaryData(
        moves: [
          for (final (id, kurus) in [
            ('a', 150050),
            ('b', 45000),
            ('c', 5000),
            ('d', 4999),
          ])
            mv(
              id,
              amount: kurus,
              date: DateTime(2026, 11, 3),
              note: id,
              category: 'market',
              account: 'is',
            ),
        ],
      ),
      const SummaryOptions(round: true),
    );
    expect(section(doc, 'En büyük 5 gider'), [
      '1. a (Market): ~₺1.500',
      '2. b (Market): ~₺500',
      '3. c (Market): ~₺100',
      '4. d (Market): ~₺0',
    ]);
    expect(section(doc, 'Genel'), contains('| Kalan | −~₺2.100 | — | — |'));
    expect(
      section(doc, 'Hesaplar ve bakiyeler'),
      contains('| Maaş hesabı | −~₺1.200 | ~₺5.000 |'),
    );
    // Shares come from the exact amounts.
    expect(
      section(doc, 'Kategorilere göre gider').last,
      '| Market | ~₺2.100 | %100 | — | ~₺1.000 (aşıldı) |',
    );
  });

  group('privacy', () {
    const n = SummaryNames.marked;

    test('without the switches the names are there', () {
      final doc = build(names: n);
      for (final name in [
        ...n.shops,
        n.account,
        n.card,
        n.secondCard,
        n.loan,
      ]) {
        expect(doc, contains(name), reason: name);
      }
      // Banks are never written.
      expect(doc, isNot(contains(n.bank)));
    });

    test('hiding shops leaves no description or person', () {
      final doc = build(
        names: n,
        options: const SummaryOptions(hideShops: true),
      );
      for (final name in n.shops) {
        expect(doc, isNot(contains(name)), reason: name);
      }
      expect(
        section(doc, 'Bu ayın hareketleri'),
        containsAll([
          '| 25 | Diğer (taksit 2/6) | Diğer | ${n.card} | −₺1.000 |',
          '| 16 | Borç ödemesi | — | ${n.account} → Şahsi borç | ₺250 |',
          '| 3 | Market | Market | ${n.card} | −₺1.500,50 |',
        ]),
      );
      expect(
        section(doc, 'En büyük 5 gider'),
        contains('2. Market (Market): ₺1.500,50'),
      );
      expect(
        section(doc, 'Tekrarlayan gelir ve giderler')[2],
        startsWith('| Diğer | Gider |'),
      );
      expect(
        section(doc, 'Krediler ve borçlar').last,
        '| Şahsi borç | ₺1.500 | — | — |',
      );
    });

    test('hiding names numbers cards, accounts and loans', () {
      final moves = [
        ...summaryMoves(n),
        mv(
          'to-old',
          kind: 'transfer',
          amount: 100,
          date: DateTime(2026, 11, 5),
          account: 'is',
          toAccount: 'old',
        ),
        mv(
          'old-card',
          kind: 'card_payment',
          amount: 100,
          date: DateTime(2026, 11, 4),
          account: 'old',
          card: 'oldcard',
        ),
      ];
      final doc = buildSummary(
        l10nTr,
        summaryData(n: n, moves: moves),
        const SummaryOptions(hideNames: true),
      );
      for (final name in n.wallet) {
        expect(doc, isNot(contains(name)), reason: name);
      }
      expect(section(doc, 'Hesaplar ve bakiyeler').skip(2), [
        '| Nakit | ₺450 | — |',
        '| Hesap 1 | −₺1.200 | ₺5.000 |',
      ]);
      expect(section(doc, 'Kartlar')[3], startsWith('| Kart 2 |'));
      expect(
        section(doc, 'Krediler ve borçlar'),
        contains('| Kredi 1 | ₺51.750 | ₺3.450 | 15 |'),
      );
      expect(
        section(doc, 'Bu ayın hareketleri'),
        containsAll([
          '| 25 | Kredi 1 | Diğer | Hesap 1 | −₺3.450 |',
          '| 5 | Aktarım | — | Hesap 1 → Hesap 2 | ₺1 |',
          '| 4 | Kart ödemesi | — | Hesap 2 → Kart 3 | ₺1 |',
        ]),
      );
      expect(
        section(doc, 'Tekrarlayan gelir ve giderler').last,
        startsWith('| Kredi 1 |'),
      );
    });

    test('a renamed cash account is hidden too', () {
      const renamed = SummaryNames(cash: 'S-nakit');
      expect(build(names: renamed), contains('S-nakit'));
      final doc = build(
        names: renamed,
        options: const SummaryOptions(hideNames: true),
      );
      expect(doc, isNot(contains('S-nakit')));
      expect(
        section(doc, 'Hesaplar ve bakiyeler'),
        contains('| Nakit | ₺450 | — |'),
      );
      expect(
        section(doc, 'Bu ayın hareketleri'),
        contains('| 20 | Kahve | Yemek | Nakit | −₺450 |'),
      );
    });

    test('both switches together leave no name at all', () {
      final doc = build(
        names: n,
        options: const SummaryOptions(hideShops: true, hideNames: true),
      );
      expect(doc, isNot(contains('S-')));
    });
  });

  test('a cell cannot break its table', () {
    final doc = buildSummary(
      l10nTr,
      summaryData(
        moves: [
          mv(
            'odd',
            amount: 100,
            date: DateTime(2026, 11, 3),
            note: '=a|b\r\nc;"d',
            category: 'market',
            account: 'is',
          ),
        ],
        n: const SummaryNames(account: 'He|sap'),
      ),
      const SummaryOptions(),
    );
    expect(
      section(doc, 'Bu ayın hareketleri').last,
      '| 3 | =a/b c;"d | Market | He/sap | −₺1 |',
    );
    expect(section(doc, 'En büyük 5 gider'), ['1. =a/b c;"d (Market): ₺1']);
  });

  test('the file name and the length estimate', () {
    expect(summaryFileName(l10nTr, YearMonth(2026, 3)), 'melfi-2026-03.md');
    expect(summaryTokens('abcdefgh'), 3);
  });

  test('options change one at a time', () {
    const all = SummaryOptions();
    expect(all.moves && all.accounts && all.cards && all.recurring, isTrue);
    expect(all.hideShops || all.hideNames || all.round, isFalse);
    expect(all.goal, SummaryGoal.saving);
    final next = all.copyWith(round: true, goal: SummaryGoal.debt);
    expect(next.round, isTrue);
    expect(next.goal, SummaryGoal.debt);
    expect(next.moves, isTrue);
  });

  test('in English: the title, the rules and the sections in order', () {
    final doc = buildSummary(l10nEn, summaryData(), const SummaryOptions());
    expect(doc.split('\n').first, '# Melfi · November 2026 summary');
    expect(headings(doc), [
      '# Melfi · November 2026 summary',
      '## Overview',
      '## Expenses by category',
      '## 5 largest expenses',
      '## Recurring income and expenses (current, November 30, 2026)',
      '## Accounts and balances (current, November 30, 2026)',
      '## Cards (current, November 30, 2026)',
      '## Loans and debts (current, November 30, 2026)',
      '## Recent months',
      '## This month’s transactions',
      '## What I ask of you',
    ]);
    expect(
      doc.split('\n').last,
      'If anything is missing, do not guess; ask me first.',
    );
  });
}
