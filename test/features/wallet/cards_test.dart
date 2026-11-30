import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/data/repos/cards_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/wallet/card_face.dart';
import 'package:melfi/features/wallet/cards_section.dart';
import 'package:melfi/features/wallet/wallet_model.dart';

import '../../support/host.dart';
import '../../support/wallet.dart';

void main() {
  late FakeCards repo;
  String? selected;

  final sample = testWallet(
    cards: [
      cardRow('max', name: 'Maximum', debt: 1230000, limit: 6000000),
      cardRow(
        'bonus',
        name: 'Bonus',
        bank: 'Garanti BBVA',
        last4: '1190',
        theme: 1,
        debt: 310000,
        limit: 2000000,
        cut: 22,
        due: 2,
        order: 1,
      ),
    ],
    settings: {defaultPaymentKey: 'card:max'},
  );

  Future<void> pump(
    WidgetTester t, {
    Wallet? wallet,
    AppPrefs prefs = const AppPrefs(),
    Size size = const Size(390, 844),
    double textScale = 1,
    String? initial,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    repo = FakeCards();
    selected = initial;
    await t.pumpWidget(
      host(
        StatefulBuilder(
          builder: (context, setState) => ListView(
            padding: const EdgeInsets.all(20),
            children: [
              CardsSection(
                selectedId: selected,
                onSelect: (id) => setState(() => selected = id),
              ),
            ],
          ),
        ),
        textScale: textScale,
        overrides: [
          walletProvider.overrideWithValue(AsyncData(wallet ?? sample)),
          initialPrefsProvider.overrideWithValue(prefs),
          cardsRepoProvider.overrideWithValue(repo),
          clockProvider.overrideWithValue(() => DateTime(2026, 11, 30, 10)),
        ],
      ),
    );
    await t.pumpAndSettle();
  }

  ProviderContainer container(WidgetTester t) =>
      ProviderScope.containerOf(t.element(find.byType(CardsSection)));

  Future<void> openForm(WidgetTester t) async {
    openNewCard(t.element(find.byType(CardsSection)));
    await t.pumpAndSettle();
  }

  Finder field(String label) =>
      find.byWidgetPredicate((w) => w is MTextField && w.label == label);
  Future<void> type(WidgetTester t, String label, String text) => t.enterText(
    find.descendant(of: field(label), matching: find.byType(TextField)),
    text,
  );

  testWidgets('totals and stack', (t) async {
    await pump(t);
    expect(find.text('Toplam borç'), findsOneWidget);
    expect(find.text('₺15.400'), findsOneWidget);
    expect(find.text('Kalan limit'), findsOneWidget);
    expect(find.text('₺64.600'), findsOneWidget);
    expect(find.byType(CardFace), findsNWidgets(2));
    expect(find.text('İş Bankası · Varsayılan'), findsOneWidget);
    expect(find.text('Ayrıntı için bir karta dokun'), findsOneWidget);
  });

  testWidgets('empty state opens the form', (t) async {
    await pump(t, wallet: testWallet());
    expect(find.text('Henüz kart eklemedin.'), findsOneWidget);
    await t.tap(find.text('Kart ekle'));
    await t.pumpAndSettle();
    expect(find.text('Yeni kart'), findsOneWidget);
  });

  testWidgets('selecting shows the panel', (t) async {
    await pump(t);
    await t.tap(find.text('Maximum'));
    await t.pumpAndSettle();
    expect(selected, 'max');
    expect(find.text('Hesap kesim'), findsOneWidget);
    expect(find.text('25 Ara'), findsOneWidget);
    expect(find.text('25 gün sonra'), findsOneWidget);
    expect(find.text('Son ödeme'), findsOneWidget);
    expect(find.text('5 Ara'), findsOneWidget);
    expect(find.text('5 gün sonra'), findsOneWidget);
    expect(find.text('₺47.700'), findsOneWidget);
    expect(find.text('₺12.300 dolu'), findsOneWidget);
    expect(find.text('Limit ₺60.000'), findsOneWidget);
    expect(find.text('Ayrıntı için bir karta dokun'), findsNothing);
  });

  testWidgets('swatches switch the selected card', (t) async {
    await pump(t, initial: 'max');
    await t.tap(find.bySemanticsLabel('Bonus kartı'));
    await t.pumpAndSettle();
    expect(selected, 'bonus');
  });

  testWidgets('over limit and overpaid wording', (t) async {
    await pump(
      t,
      wallet: testWallet(
        cards: [
          cardRow('over', name: 'Aşan', debt: 7000000, limit: 6000000),
          cardRow('paid', name: 'Fazla', debt: -50000, order: 1),
        ],
      ),
    );
    expect(find.text('Limit aşımı ₺10.000'), findsOneWidget);
    expect(find.text('fazla ödeme'), findsOneWidget);
    expect(find.text('₺70.000'), findsWidgets);
    await t.tap(find.text('Aşan'));
    await t.pumpAndSettle();
    expect(find.text('Limit aşımı'), findsOneWidget);
    final track = t.getSize(find.byKey(const Key('shareTrack')));
    final fill = t.getSize(find.byKey(const Key('shareFill')));
    expect(fill.width, lessThanOrEqualTo(track.width));
    await t.tap(find.bySemanticsLabel('Fazla kartı'));
    await t.pumpAndSettle();
    expect(find.text('₺500 fazla ödeme'), findsOneWidget);
  });

  testWidgets('hidden amounts', (t) async {
    await pump(t, prefs: const AppPrefs(hideAmounts: true), initial: 'max');
    final digits = RegExp(r'₺\d');
    for (final w in t.widgetList<Text>(find.byType(Text))) {
      expect(digits.hasMatch(w.data ?? ''), isFalse, reason: w.data);
    }
    expect(find.textContaining('₺•••'), findsWidgets);
  });

  testWidgets('the preview follows the form', (t) async {
    await pump(t);
    await openForm(t);
    await type(t, 'Kart adı', 'Axess');
    await t.pump();
    final preview = find.byType(CardFace).last;
    expect(
      find.descendant(of: preview, matching: find.text('Axess')),
      findsOneWidget,
    );
    await t.tap(find.bySemanticsLabel('Orman'));
    await t.pump();
    final face = t.widget<Container>(
      find.descendant(of: preview, matching: find.byType(Container)).first,
    );
    final gradient = (face.decoration! as BoxDecoration).gradient!;
    expect(gradient.colors.first, const Color(0xFF2A6355));
  });

  testWidgets('form errors', (t) async {
    await pump(t);
    await openForm(t);
    await type(t, 'Son 4 hane', '12a');
    await type(t, 'Limit (₺)', '0');
    await type(t, 'Güncel borç (₺)', '1,234');
    await t.ensureVisible(find.text('Kartı ekle'));
    await t.tap(find.text('Kartı ekle'));
    await t.pumpAndSettle();
    for (final error in [
      'Kart adını yaz.',
      'Banka adını yaz.',
      'Son 4 haneyi rakamla yaz ya da boş bırak.',
      'Limiti yaz.',
      'Tutarı 1.250,50 gibi yaz.',
      'Kesim ve son ödeme gününü seç.',
    ]) {
      expect(find.text(error), findsOneWidget, reason: error);
    }
    expect(repo.calls, isEmpty);
  });

  testWidgets('valid form saves once on double tap', (t) async {
    await pump(t);
    final gate = Completer<void>();
    repo.delay = () => gate.future;
    await openForm(t);
    await type(t, 'Banka', 'Akbank');
    await type(t, 'Kart adı', 'Axess');
    await type(t, 'Son 4 hane', '7730');
    await type(t, 'Limit (₺)', '30.000');
    await type(t, 'Güncel borç (₺)', '1.250,50');
    await t.tap(find.bySemanticsLabel('Orman'));
    await t.ensureVisible(find.text('Hesap kesim günü'));
    await t.tap(find.text('Hesap kesim günü'));
    await t.pump();
    await t.ensureVisible(find.text('28'));
    await t.tap(find.text('28'));
    await t.pump();
    expect(find.text('Ayın 28. günü'), findsOneWidget);
    await t.ensureVisible(find.text('9'));
    await t.tap(find.text('9'));
    await t.pump();
    expect(find.text('Ayın 9. günü'), findsOneWidget);
    await t.ensureVisible(find.text('Kartı ekle'));
    await t.tap(find.text('Kartı ekle'));
    await t.pump();
    await t.tap(find.text('Kartı ekle'), warnIfMissed: false);
    gate.complete();
    await t.pumpAndSettle();
    expect(repo.calls, ['add Axess|Akbank|7730|3|3000000|125050|28|9']);
    expect(container(t).read(toastProvider)?.message, 'Kart cüzdana eklendi');
    container(t).read(toastProvider.notifier).undo();
    await t.pump();
    expect(repo.calls.last, 'remove new');
  });

  testWidgets('edit has no debt field', (t) async {
    await pump(t, initial: 'max');
    await t.tap(find.text('Kartı düzenle'));
    await t.pumpAndSettle();
    expect(find.text('Kartı düzenle'), findsWidgets);
    expect(field('Güncel borç (₺)'), findsNothing);
    expect(find.text('Ayın 25. günü'), findsOneWidget);
    await type(t, 'Kart adı', 'Maximum Gold');
    await t.ensureVisible(find.text('Kaydet'));
    await t.tap(find.text('Kaydet'));
    await t.pumpAndSettle();
    expect(repo.calls, [
      'update max Maximum Gold|İş Bankası|4821|0|6000000|25|5',
    ]);
    expect(
      container(t).read(toastProvider)?.message,
      'Maximum Gold güncellendi',
    );
  });

  testWidgets('debt fix saves and undo restores', (t) async {
    await pump(t, initial: 'max');
    await t.ensureVisible(find.text('Borcu düzelt'));
    await t.tap(find.text('Borcu düzelt'));
    await t.pumpAndSettle();
    expect(
      find.text('Maximum kartında şu an ne kadar borç var? (₺)'),
      findsOneWidget,
    );
    expect(find.text('12.300'), findsOneWidget);
    await t.enterText(find.byType(TextField), '10.000');
    await t.tap(find.text('Kaydet'));
    await t.pumpAndSettle();
    expect(repo.calls, ['correctDebt max 1000000']);
    expect(
      container(t).read(toastProvider)?.message,
      'Maximum borcu düzeltildi',
    );
    container(t).read(toastProvider.notifier).undo();
    await t.pump();
    expect(repo.calls.last, 'restore max null');
  });

  testWidgets('archive shows the undo toast and deselects', (t) async {
    await pump(t, initial: 'max');
    await t.ensureVisible(find.text('Kartı arşivle'));
    await t.tap(find.text('Kartı arşivle'));
    await t.pumpAndSettle();
    expect(repo.calls, ['archive max']);
    expect(selected, isNull);
    expect(container(t).read(toastProvider)?.message, 'Maximum arşivlendi');
  });

  testWidgets('no overflow at 320×640, text scale 1.6', (t) async {
    final long = 'Türkiye Cumhuriyeti Ziraat Bankası A.Ş.'.padRight(40, 'x');
    final wallet = testWallet(
      cards: [
        cardRow('a', name: long, bank: long, debt: 123456789, limit: 100000000),
        cardRow('b', name: long, bank: long, order: 1),
      ],
    );
    await pump(t, wallet: wallet, size: const Size(320, 640), textScale: 1.6);
    expect(t.takeException(), isNull);
    await pump(
      t,
      wallet: wallet,
      size: const Size(320, 640),
      textScale: 1.6,
      initial: 'a',
    );
    expect(t.takeException(), isNull);
    await openForm(t);
    expect(t.takeException(), isNull);
  });

  testWidgets('panel figures sit at the right edge', (t) async {
    await pump(
      t,
      initial: 'z',
      wallet: testWallet(cards: [cardRow('z', name: 'Z', limit: 100)]),
    );
    final panel = t.getTopRight(find.byType(MCard).first).dx;
    expect(t.getTopRight(find.text('₺0 dolu')).dx, closeTo(panel - 15, 1));
  });

  testWidgets('a slow archive still offers undo', (t) async {
    await pump(t, initial: 'max');
    repo.delay = () => Future<void>.delayed(const Duration(milliseconds: 200));
    await t.ensureVisible(find.text('Kartı arşivle'));
    await t.tap(find.text('Kartı arşivle'));
    await t.pump(const Duration(milliseconds: 300));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(container(t).read(toastProvider)?.message, 'Maximum arşivlendi');
  });

  testWidgets('a large amount is never cut on the face', (t) async {
    await pump(
      t,
      textScale: 1.3,
      wallet: testWallet(
        cards: [cardRow('big', name: 'Big', debt: 123456789, limit: 999999999)],
      ),
    );
    for (final text in ['₺1.234.567,89', 'Kalan ₺8.765.432,10']) {
      final paragraph = t.renderObject<RenderParagraph>(
        find
            .descendant(of: find.byType(CardFace), matching: find.text(text))
            .first,
      );
      expect(paragraph.didExceedMaxLines, isFalse, reason: text);
    }
  });

  testWidgets('hidden amounts do not leak into the debt fix', (t) async {
    await pump(t, initial: 'max', prefs: const AppPrefs(hideAmounts: true));
    await t.ensureVisible(find.text('Borcu düzelt'));
    await t.tap(find.text('Borcu düzelt'));
    await t.pumpAndSettle();
    expect(find.text('12.300'), findsNothing);
    await t.tap(find.text('Kaydet'));
    await t.pumpAndSettle();
    expect(repo.calls, ['correctDebt max 1230000'], reason: 'blank keeps it');
  });

  testWidgets('hidden amounts do not leak into the card edit form', (t) async {
    await pump(t, initial: 'max', prefs: const AppPrefs(hideAmounts: true));
    await t.tap(find.text('Kartı düzenle'));
    await t.pumpAndSettle();
    expect(find.text('60.000'), findsNothing);
    await t.ensureVisible(find.text('Kaydet'));
    await t.tap(find.text('Kaydet'));
    await t.pumpAndSettle();
    expect(repo.calls.single, contains('|6000000|'));
  });
}
