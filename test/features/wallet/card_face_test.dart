import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/features/wallet/card_face.dart';

import '../../support/host.dart';
import '../../support/l10n.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

const _max = CardFaceData(
  name: 'Maximum',
  bank: 'İş Bankası',
  last4: '4821',
  theme: 0,
  art: 0,
  debtText: '₺12.300',
  debtLabel: 'borç',
  leftText: 'Kalan ₺47.700',
  dueText: 'Son ödeme 5 Ara',
  isDefault: true,
);

List<String> _skinNames(AppLocalizations l10n) => [
  for (var i = 0; i < cardSkins.length; i++) cardSkinName(l10n, i),
];

void main() {
  test('21 colours with readable text, the first six unchanged', () {
    expect(_skinNames(l10nTr).take(6), [
      'Siyah',
      'Kobalt',
      'Gümüş',
      'Orman',
      'Mürdüm',
      'Kum',
    ]);
    expect(cardSkins, hasLength(21));
    expect(_skinNames(l10nTr).toSet(), hasLength(21));
    // Colours only: no bank is named, not even to a screen reader.
    for (final bank in [
      'Ziraat',
      'Akbank',
      'İş',
      'Yapı',
      'Halk',
      'Garanti',
      'TEB',
      'Vakıf',
      'ING',
      'QNB',
      'Enpara',
      'Kuveyt',
      'Banka',
    ]) {
      expect(
        _skinNames(l10nTr).where((n) => n.contains(bank)),
        isEmpty,
        reason: bank,
      );
    }
    for (final s in cardSkins) {
      expect(s.stops, hasLength(3), reason: '${cardSkins.indexOf(s)}');
      expect(s.positions, hasLength(3), reason: '${cardSkins.indexOf(s)}');
      expect(
        _contrast(s.fg, s.stops[1]),
        greaterThanOrEqualTo(4.5),
        reason: '${cardSkins.indexOf(s)}',
      );
    }
    expect(cardSkins[3].stops.first, const Color(0xFF2A6355));
  });

  test('new colours keep text readable across the whole gradient', () {
    // The small bank line sits top left, on the first stop.
    for (final s in cardSkins.skip(6)) {
      for (final stop in s.stops) {
        expect(
          _contrast(s.fg, stop),
          greaterThanOrEqualTo(4.5),
          reason: '${cardSkins.indexOf(s)} $stop',
        );
      }
    }
  });

  test('an unknown colour is the first', () {
    expect(skinOf(-1), cardSkins.first);
    expect(skinOf(63), cardSkins.first);
    expect(skinOf(20), cardSkins[20]);
  });

  test('English names are different from the Turkish ones', () {
    expect(_skinNames(l10nEn).take(2), ['Black', 'Cobalt']);
    expect(cardPatternName(l10nEn, 0), isNot(cardPatternName(l10nTr, 0)));
  });

  test('ten patterns, named for screen readers only', () {
    expect(
      [for (var i = 0; i < cardPatternCount; i++) cardPatternName(l10nTr, i)],
      [
        'Yaylar',
        'Çaprazlar',
        'Dalgalar',
        'Noktalar',
        'Çizgiler',
        'Kareler',
        'Kıvrımlar',
        'Halkalar',
        'Zikzak',
        'Düz',
      ],
    );
  });

  for (var art = 0; art < 11; art++) {
    testWidgets('pattern $art paints ${art == 9 ? 'nothing' : 'lines'}', (
      t,
    ) async {
      await t.pumpWidget(
        host(
          CardFace(
            data: CardFaceData(
              name: 'K',
              bank: 'B',
              theme: 0,
              art: art,
              debtText: '₺0',
              debtLabel: 'borç',
              leftText: '',
            ),
          ),
        ),
      );
      final pattern = find.byKey(const Key('cardPattern'));
      // 10 is unknown and draws the first.
      expect(pattern, art == 9 ? paintsNothing : isNot(paintsNothing));
    });
  }

  testWidgets('shows name, bank, digits, debt and remaining', (t) async {
    await t.pumpWidget(host(const CardFace(data: _max)));
    for (final text in [
      'Maximum',
      'İş Bankası · Varsayılan',
      '•••• •••• •••• 4821',
      '₺12.300',
      'borç',
      'Kalan ₺47.700',
      'Son ödeme 5 Ara',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(t.getSize(find.byType(CardFace)), const Size(350, 221));
  });

  testWidgets('scales with width', (t) async {
    await t.pumpWidget(host(const CardFace(data: _max, width: 175)));
    expect(t.getSize(find.byType(CardFace)), const Size(175, 110.5));
  });

  testWidgets('no digits row without last four', (t) async {
    await t.pumpWidget(
      host(
        const CardFace(
          data: CardFaceData(
            name: 'Bonus',
            bank: 'Garanti BBVA',
            theme: 1,
            art: 1,
            debtText: '₺0',
            debtLabel: 'borç',
            leftText: 'Kalan ₺20.000',
          ),
        ),
      ),
    );
    expect(find.textContaining('••••'), findsNothing);
    expect(find.text('Garanti BBVA'), findsOneWidget);
  });

  testWidgets('long names at 320 px and text scale 1.6 do not overflow', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final long = 'Türkiye Cumhuriyeti Ziraat Bankası A.Ş.'.padRight(40, 'x');
    for (final theme in [0, 2, 5]) {
      await t.pumpWidget(
        host(
          CardFace(
            width: 280,
            data: CardFaceData(
              name: long,
              bank: long,
              last4: '0356',
              theme: theme,
              art: theme % 3,
              debtText: '₺1.234.567,89',
              debtLabel: 'fazla ödeme',
              leftText: 'Limit aşımı ₺1.234.567,89',
              dueText: 'Son ödeme 25 Ara',
            ),
          ),
          textScale: 1.6,
        ),
      );
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('is one semantics node with the card summary', (t) async {
    final semantics = t.ensureSemantics();
    await t.pumpWidget(host(const CardFace(data: _max)));
    expect(
      find.bySemanticsLabel('Maximum kartı, borç ₺12.300'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Maximum'), findsNothing);
    semantics.dispose();
  });

  testWidgets('right-hand texts sit at the right edge', (t) async {
    await t.pumpWidget(
      host(
        const CardFace(
          data: CardFaceData(
            name: 'Maximum',
            bank: 'İş Bankası',
            theme: 0,
            art: 0,
            debtText: '₺0',
            debtLabel: 'borç',
            leftText: '₺1',
          ),
        ),
      ),
    );
    final face = t.getTopRight(find.byType(CardFace)).dx;
    for (final text in ['₺0', 'borç', '₺1']) {
      expect(
        t.getTopRight(find.text(text)).dx,
        closeTo(face - 20, 1),
        reason: text,
      );
    }
  });

  testWidgets('overpaid face says fazla ödeme', (t) async {
    final semantics = t.ensureSemantics();
    await t.pumpWidget(
      host(
        const CardFace(
          data: CardFaceData(
            name: 'Bonus',
            bank: 'Garanti BBVA',
            theme: 1,
            art: 1,
            debtText: '₺2.000',
            debtLabel: 'fazla ödeme',
            leftText: 'Kalan ₺22.000',
          ),
        ),
      ),
    );
    expect(
      find.bySemanticsLabel('Bonus kartı, fazla ödeme ₺2.000'),
      findsOneWidget,
    );
    semantics.dispose();
  });
}
