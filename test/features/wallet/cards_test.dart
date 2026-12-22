import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/data/sync/user_edits.dart';
import 'package:melfi/features/savings/savings_model.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/data/repos/cards_repo.dart';
import 'package:melfi/data/repos/categories_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/wallet/card_face.dart';
import 'package:melfi/features/wallet/cards_section.dart';
import 'package:melfi/features/wallet/wallet_ui.dart';
import 'package:melfi/features/wallet/wallet_model.dart';
import 'package:melfi/features/wallet/wallet_motion.dart';

import '../../support/edits.dart';
import '../../support/host.dart';
import '../../support/ledger.dart';
import '../../support/wallet.dart';
import '../../support/l10n.dart';

void main() {
  late FakeCards repo;
  late FakeMoves moves;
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
    bool reduceMotion = false,
    String? initial,
    WalletPane? pane,
    List<Movement> items = const [],
    List<InstallmentPurchase> purchases = const [],
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    repo = FakeCards();
    final w = wallet ?? sample;
    moves = FakeMoves(
      moves: items,
      purchases: purchases,
      names: {
        for (final a in w.accounts) a.account.id: a.account.name,
        for (final c in w.cards) c.card.id: c.card.name,
      },
    );
    selected = initial;
    await t.pumpWidget(
      host(
        StatefulBuilder(
          builder: (context, setState) => ListView(
            padding: const EdgeInsets.all(20),
            children: [
              CardsSection(
                selectedId: selected,
                pane: pane,
                onSelect: (id) => setState(() => selected = id),
              ),
            ],
          ),
        ),
        textScale: textScale,
        reduceMotion: reduceMotion,
        overrides: [
          walletProvider.overrideWithValue(AsyncData(w)),
          userEditsProvider.overrideWithValue(PlainEdits()),
          reservedProvider.overrideWithValue(const {}),
          initialPrefsProvider.overrideWithValue(prefs),
          cardsRepoProvider.overrideWithValue(repo),
          movesRepoProvider.overrideWithValue(moves),
          categoriesRepoProvider.overrideWithValue(FakeCategories()),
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

  testWidgets('the panel opens over Motion.fold', (t) async {
    await pump(t);
    double height() => t
        .getSize(
          find
              .ancestor(
                of: find.byKey(const Key('cardPanel-max')),
                matching: find.byType(ClipRect),
              )
              .first,
        )
        .height;
    await t.tap(find.text('Maximum'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    final partial = height();
    await t.pumpAndSettle();
    expect(partial / height(), closeTo(Motion.ui.transform(100 / 450), 0.03));
  });

  group('moving a card', () {
    Future<void> move(
      WidgetTester t,
      String id, {
      double dy = 80,
      PointerDeviceKind kind = PointerDeviceKind.touch,
    }) async {
      final g = await t.startGesture(
        t.getTopLeft(find.byKey(Key('card-$id'))) + const Offset(100, 30),
        kind: kind,
      );
      if (kind == PointerDeviceKind.mouse) {
        await g.moveBy(const Offset(0, 20));
      } else {
        await t.pump(kLongPressTimeout + const Duration(milliseconds: 60));
      }
      await g.moveBy(Offset(0, dy));
      await t.pump();
      await g.up();
      await t.pumpAndSettle();
    }

    String? toast(WidgetTester t) => container(t).read(toastProvider)?.message;

    testWidgets('saves the order and offers undo', (t) async {
      await pump(t);
      await move(t, 'max');
      expect(repo.calls, ['reorder bonus,max']);
      expect(toast(t), 'Sıra değişti');
      container(t).read(toastProvider.notifier).undo();
      await t.pumpAndSettle();
      expect(repo.calls.last, 'restoreOrder null manual');
    });

    testWidgets('from a sorted order it says the order is manual', (t) async {
      await pump(
        t,
        wallet: testWallet(
          cards: sample.cards.map((v) => v.card).toList(),
          settings: {cardSortKey: 'debt'},
        ),
      );
      final first = container(t).read(walletProvider).value!.cards.first;
      await move(t, first.card.id);
      expect(repo.calls, hasLength(1));
      expect(toast(t), 'Sıra elle ayarlandı');
      container(t).read(toastProvider.notifier).undo();
      await t.pumpAndSettle();
      expect(repo.calls.last, 'restoreOrder null debt');
    });

    testWidgets('undo puts back the stored order', (t) async {
      await pump(
        t,
        wallet: testWallet(
          cards: sample.cards.map((v) => v.card).toList(),
          settings: {cardOrderKey: 'max,bonus'},
        ),
      );
      await move(t, 'max');
      container(t).read(toastProvider.notifier).undo();
      await t.pumpAndSettle();
      expect(repo.calls.last, 'restoreOrder max,bonus manual');
    });

    testWidgets('dropping where it was saves nothing', (t) async {
      await pump(t);
      await move(t, 'max', dy: 10);
      expect(repo.calls, isEmpty);
      expect(toast(t), isNull);
    });

    testWidgets('a failed save says so', (t) async {
      await pump(t);
      repo.failReorder = true;
      await move(t, 'max');
      expect(toast(t), 'Kaydedilemedi.');
    });

    testWidgets('a slow save still offers undo', (t) async {
      await pump(t);
      repo.delay = () =>
          Future<void>.delayed(const Duration(milliseconds: 200));
      await move(t, 'max');
      await t.pump(const Duration(milliseconds: 300));
      expect(t.takeException(), isNull);
      expect(toast(t), 'Sıra değişti');
    });

    testWidgets('next to the details a mouse drag reorders', (t) async {
      await pump(t, pane: WalletPane.side, size: const Size(900, 900));
      await move(t, 'max', kind: PointerDeviceKind.mouse);
      expect(repo.calls, ['reorder bonus,max']);
    });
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
    expect(find.textContaining('₺***'), findsWidgets);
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

  testWidgets('the form offers every colour and pattern, without names', (
    t,
  ) async {
    await pump(t);
    await openForm(t);
    for (final label in [
      for (var i = 0; i < cardSkins.length; i++) cardSkinName(l10nTr, i),
      for (var i = 0; i < cardPatternCount; i++) cardPatternName(l10nTr, i),
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
      expect(find.text(label), findsNothing, reason: label);
    }
    // A new card starts on the first pattern.
    expect(
      t
          .getSemantics(find.bySemanticsLabel('Yaylar'))
          .flagsCollection
          .isSelected
          .toBoolOrNull(),
      isTrue,
    );
  });

  testWidgets('the form saves the pattern picked', (t) async {
    await pump(t, initial: 'max');
    await t.ensureVisible(find.text('Kartı düzenle'));
    await t.pumpAndSettle();
    await t.tap(find.text('Kartı düzenle'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.bySemanticsLabel('Halkalar'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Halkalar'));
    await t.pump();
    final preview = find.byType(CardFace).last;
    expect(t.widget<CardFace>(preview).data.art, 7);
    await t.ensureVisible(find.text('Kaydet'));
    await t.pumpAndSettle();
    await t.tap(find.text('Kaydet'));
    await t.pumpAndSettle();
    expect(repo.lastPattern, 7);
  });

  testWidgets('editing shows the card\'s own pattern picked', (t) async {
    await pump(t, initial: 'max');
    final art = t.widget<CardFace>(find.byType(CardFace).first).data.art;
    await t.ensureVisible(find.text('Kartı düzenle'));
    await t.pumpAndSettle();
    await t.tap(find.text('Kartı düzenle'));
    await t.pumpAndSettle();
    final picked = find.bySemanticsLabel(cardPatternName(l10nTr, art));
    expect(
      t.getSemantics(picked).flagsCollection.isSelected.toBoolOrNull(),
      isTrue,
    );
  });

  testWidgets('form errors', (t) async {
    await pump(t);
    await openForm(t);
    await type(t, 'Son 4 hane', '12a');
    await type(t, 'Limit (₺)', '0');
    await type(t, 'Toplam borç (₺)', '1,234');
    await t.ensureVisible(find.text('Kartı ekle'));
    await t.pumpAndSettle();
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
    await type(t, 'Toplam borç (₺)', '1.250,50');
    await t.ensureVisible(find.bySemanticsLabel('Orman'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Orman'));
    await t.ensureVisible(find.text('Hesap kesim günü'));
    await t.pumpAndSettle();
    await t.tap(find.text('Hesap kesim günü'));
    await t.pump();
    await t.ensureVisible(find.text('28'));
    await t.pumpAndSettle();
    await t.tap(find.text('28'));
    await t.pump();
    expect(find.text('Ayın 28. günü'), findsOneWidget);
    await t.ensureVisible(find.text('9'));
    await t.pumpAndSettle();
    await t.tap(find.text('9'));
    await t.pump();
    expect(find.text('Ayın 9. günü'), findsOneWidget);
    await t.ensureVisible(find.text('Kartı ekle'));
    await t.pumpAndSettle();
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

  testWidgets('Kartı düzenle is a button beside Borcu düzelt', (t) async {
    await pump(t, initial: 'max');
    final edit = find.widgetWithText(MButton, 'Kartı düzenle');
    final debt = find.widgetWithText(MButton, 'Borcu düzelt');
    expect(edit, findsOneWidget);
    expect(find.text('Kartı düzenle'), findsOneWidget);
    expect(t.getRect(edit).top, t.getRect(debt).top);
    expect(t.getRect(edit).right, lessThan(t.getRect(debt).left));
  });

  testWidgets('edit has no debt field', (t) async {
    await pump(t, initial: 'max');
    await t.ensureVisible(find.text('Kartı düzenle'));
    await t.pumpAndSettle();
    await t.tap(find.text('Kartı düzenle'));
    await t.pumpAndSettle();
    expect(find.text('Kartı düzenle'), findsWidgets);
    expect(field('Toplam borç (₺)'), findsNothing);
    expect(find.text('Ayın 25. günü'), findsOneWidget);
    await type(t, 'Kart adı', 'Maximum Gold');
    await t.ensureVisible(find.text('Kaydet'));
    await t.pumpAndSettle();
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
    await t.pumpAndSettle();
    await t.tap(find.text('Borcu düzelt'));
    await t.pumpAndSettle();
    expect(find.text('Maximum kartının toplam borcu (₺)'), findsOneWidget);
    expect(find.text('12.300'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, '10.000');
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

  testWidgets('debt fix from the available limit saves limit minus it', (
    t,
  ) async {
    await pump(t, initial: 'max');
    await t.ensureVisible(find.text('Borcu düzelt'));
    await t.pumpAndSettle();
    await t.tap(find.text('Borcu düzelt'));
    await t.pumpAndSettle();
    // The limit is 60.000 ₺.
    await t.enterText(find.byType(TextField).last, '45.000');
    await t.pump();
    expect(find.text('15.000'), findsOneWidget);
    await t.tap(find.text('Kaydet'));
    await t.pumpAndSettle();
    expect(repo.calls, ['correctDebt max 1500000']);
  });

  testWidgets('typing the debt fills the available limit', (t) async {
    await pump(t, initial: 'max');
    await t.ensureVisible(find.text('Borcu düzelt'));
    await t.pumpAndSettle();
    await t.tap(find.text('Borcu düzelt'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, '10.000');
    await t.pump();
    expect(find.text('50.000'), findsOneWidget);
  });

  testWidgets('a new card takes the available limit as its debt', (t) async {
    await pump(t);
    await openForm(t);
    await type(t, 'Banka', 'Akbank');
    await type(t, 'Kart adı', 'Axess');
    await type(t, 'Limit (₺)', '30.000');
    await type(t, 'Ya da kullanılabilir limit (₺)', '25.000');
    await t.pump();
    expect(
      t
          .widget<TextField>(
            find.descendant(
              of: field('Toplam borç (₺)'),
              matching: find.byType(TextField),
            ),
          )
          .controller!
          .text,
      '5.000',
    );
  });

  testWidgets('archive shows the undo toast and deselects', (t) async {
    await pump(t, initial: 'max');
    await t.ensureVisible(find.text('Kartı arşivle'));
    await t.pumpAndSettle();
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

  group('tray', () {
    final tray = find.byKey(const Key('cardTray'));

    testWidgets("the open card's panel sits in a tray", (t) async {
      await pump(t, initial: 'max');
      expect(t.widget<Tile>(tray).kind, TileKind.tray);
      expect(
        find.descendant(
          of: tray,
          matching: find.ancestor(
            of: find.text('Hesap kesim'),
            matching: find.byType(InnerCard),
          ),
        ),
        findsOneWidget,
      );
      expect(find.byType(MCard), findsNothing);
    });

    testWidgets('no tray shows when no card is open', (t) async {
      await pump(t);
      expect(tray.evaluate().isEmpty || t.getSize(tray).height == 0, isTrue);
    });

    testWidgets('closing a card folds the tray with the panel', (t) async {
      await pump(t, initial: 'max');
      final open = t.getRect(tray).height;
      final state = t.state<State<StatefulWidget>>(
        find.byType(StatefulBuilder),
      );
      // ignore: invalid_use_of_protected_member
      state.setState(() => selected = null);
      await t.pump();
      await t.pump(Motion.fold ~/ 2);
      final clip = find
          .ancestor(of: tray, matching: find.byType(ClipRect))
          .first;
      final mid = t.getSize(clip).height;
      expect(mid, greaterThan(0));
      expect(mid, lessThan(open));
      await t.pumpAndSettle();
      expect(tray.evaluate().isEmpty || t.getSize(tray).height == 0, isTrue);
    });

    testWidgets('no cards: the empty state sits in a tray', (t) async {
      await pump(t, wallet: testWallet(cards: []));
      expect(
        find.ancestor(
          of: find.text('Henüz kart eklemedin.'),
          matching: find.byWidgetPredicate(
            (w) => w is Tile && w.kind == TileKind.tray,
          ),
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets('panel figures sit at the right edge', (t) async {
    await pump(
      t,
      initial: 'z',
      wallet: testWallet(cards: [cardRow('z', name: 'Z', limit: 100)]),
    );
    final panel = t.getTopRight(find.byType(InnerCard).first).dx;
    expect(t.getTopRight(find.text('₺0 dolu')).dx, closeTo(panel - 15, 1));
  });

  testWidgets('a slow archive still offers undo', (t) async {
    await pump(t, initial: 'max');
    repo.delay = () => Future<void>.delayed(const Duration(milliseconds: 200));
    await t.ensureVisible(find.text('Kartı arşivle'));
    await t.pumpAndSettle();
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
    await t.pumpAndSettle();
    await t.tap(find.text('Borcu düzelt'));
    await t.pumpAndSettle();
    expect(find.text('12.300'), findsNothing);
    await t.tap(find.text('Kaydet'));
    await t.pumpAndSettle();
    expect(repo.calls, ['correctDebt max 1230000'], reason: 'blank keeps it');
  });

  testWidgets('hidden amounts do not leak into the card edit form', (t) async {
    await pump(t, initial: 'max', prefs: const AppPrefs(hideAmounts: true));
    await t.ensureVisible(find.text('Kartı düzenle'));
    await t.pumpAndSettle();
    await t.tap(find.text('Kartı düzenle'));
    await t.pumpAndSettle();
    expect(find.text('60.000'), findsNothing);
    await t.ensureVisible(find.text('Kaydet'));
    await t.pumpAndSettle();
    await t.tap(find.text('Kaydet'));
    await t.pumpAndSettle();
    expect(repo.calls.single, contains('|6000000|'));
  });

  List<Movement> sixInstallments({
    String purchaseId = 'p1',
    String cardId = 'max',
    String note = 'Televizyon',
    required DateTime firstCut,
  }) => [
    for (var i = 0; i < 6; i++)
      mv(
        '${purchaseId}_$i',
        kind: 'expense',
        amount: 100000,
        date: DateTime(firstCut.year, firstCut.month + i, firstCut.day),
        note: note,
        category: 'diger',
        card: cardId,
        purchase: purchaseId,
        installmentNo: i + 1,
      ),
  ];

  testWidgets('Harcama ekle opens the form with this card', (t) async {
    await pump(t, initial: 'bonus');
    final btnFinder = find.widgetWithText(MButton, 'Harcama ekle');
    expect(btnFinder, findsOneWidget);
    final btn = t.widget<MButton>(btnFinder);
    expect(btn.kind, MButtonKind.outline);
    expect(btn.icon, Lu.plus);
    expect(btn.expand, isTrue);

    await t.ensureVisible(btnFinder);
    await t.pumpAndSettle();
    await t.tap(btnFinder);
    await t.pumpAndSettle();

    expect(find.bySemanticsLabel('Hareket ekle'), findsOneWidget);
    expect(
      t
          .getSemantics(find.bySemanticsLabel('Bonus'))
          .flagsCollection
          .isSelected
          .toBoolOrNull(),
      isTrue,
    );
  });

  testWidgets('ongoing installments', (t) async {
    final p1 = purchaseRow(
      'p1',
      card: 'max',
      note: 'Televizyon',
      total: 600000,
      count: 6,
      date: DateTime(2026, 11, 10),
    );
    await pump(
      t,
      initial: 'max',
      size: const Size(600, 844),
      purchases: [p1],
      items: sixInstallments(firstCut: DateTime(2026, 11, 25)),
    );

    expect(find.text('Süren taksitler'), findsOneWidget);
    expect(find.text('Televizyon'), findsWidgets);
    expect(find.text('₺1.000 / ay'), findsOneWidget);
    expect(find.text('1/6 · kalan 5 taksit, ₺5.000'), findsOneWidget);

    // Per-month amount sits flush at the right edge of its card.
    final instCard = find.ancestor(
      of: find.text('₺1.000 / ay'),
      matching: find.byType(InnerCard),
    );
    final cardRight = t.getTopRight(instCard).dx;
    expect(
      t.getTopRight(find.text('₺1.000 / ay')).dx,
      closeTo(cardRight - 15, 1),
    );

    // Segments: 1 text, 5 line.
    final bars = t
        .widgetList<Container>(
          find.descendant(
            of: find.byKey(const Key('ongoingSegments:p1')),
            matching: find.byType(Container),
          ),
        )
        .toList();
    expect(bars, hasLength(6));
    for (var i = 0; i < 6; i++) {
      expect(
        (bars[i].decoration! as BoxDecoration).color,
        i == 0 ? MelfiColors.light.text : MelfiColors.light.line,
      );
    }
  });

  testWidgets('a first statement next month', (t) async {
    final p1 = purchaseRow(
      'p1',
      card: 'max',
      note: 'Televizyon',
      total: 600000,
      count: 6,
      date: DateTime(2026, 11, 28),
    );
    await pump(
      t,
      initial: 'max',
      purchases: [p1],
      items: sixInstallments(firstCut: DateTime(2026, 12, 25)),
    );

    expect(find.text('Süren taksitler'), findsOneWidget);
    expect(
      find.text('İlk taksit 25 Ara ekstresine yansıyacak'),
      findsOneWidget,
    );
    final bars = t
        .widgetList<Container>(
          find.descendant(
            of: find.byKey(const Key('ongoingSegments:p1')),
            matching: find.byType(Container),
          ),
        )
        .toList();
    expect(bars, hasLength(6));
    for (final bar in bars) {
      expect((bar.decoration! as BoxDecoration).color, MelfiColors.light.line);
    }
  });

  testWidgets("Bu karttan lists this month's card movements", (t) async {
    await pump(
      t,
      initial: 'max',
      items: [
        mv(
          'm1',
          kind: 'expense',
          amount: 45000,
          date: DateTime(2026, 11, 30),
          note: 'Migros',
          category: 'market',
          card: 'max',
        ),
        mv(
          'm2',
          kind: 'expense',
          amount: 12000,
          date: DateTime(2026, 11, 29),
          note: 'Bonus harcama',
          category: 'yemek',
          card: 'bonus',
        ),
      ],
    );

    expect(find.text('Bu karttan'), findsOneWidget);
    expect(find.text('Migros'), findsOneWidget);
    expect(find.text('Bugün'), findsOneWidget);
    expect(find.text('−₺450'), findsOneWidget);
    expect(find.text('Bonus harcama'), findsNothing);

    await t.ensureVisible(find.text('Migros'));
    await t.pumpAndSettle();
    await t.tap(find.text('Migros'));
    await t.pumpAndSettle();
    expect(find.text('Ayrıntı'), findsOneWidget);

    // Close detail, switch to Bonus and check empty / own movement.
    await t.tap(
      find.descendant(
        of: find.byKey(const Key('sheet')),
        matching: find.bySemanticsLabel('Kapat'),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Bonus kartı'));
    await t.pumpAndSettle();
    expect(find.text('Bonus harcama'), findsOneWidget);
    expect(find.text('Dün'), findsOneWidget);
  });

  testWidgets('Bu karttan empty month says so', (t) async {
    await pump(t, initial: 'max');
    expect(find.text('Süren taksitler'), findsNothing);
    expect(find.text('Bu karttan'), findsOneWidget);
    expect(find.text('Bu ay bu karttan hareket yok.'), findsOneWidget);
  });

  testWidgets('hidden amounts in the panel', (t) async {
    final p1 = purchaseRow(
      'p1',
      card: 'max',
      note: 'Televizyon',
      total: 600000,
      count: 6,
      date: DateTime(2026, 11, 10),
    );
    await pump(
      t,
      initial: 'max',
      prefs: const AppPrefs(hideAmounts: true),
      purchases: [p1],
      items: [
        ...sixInstallments(firstCut: DateTime(2026, 11, 25)),
        mv(
          'm1',
          kind: 'expense',
          amount: 45000,
          date: DateTime(2026, 11, 30),
          note: 'Migros',
          category: 'market',
          card: 'max',
        ),
      ],
    );

    expect(find.text('₺*** / ay'), findsOneWidget);
    expect(find.text('1/6 · kalan 5 taksit, ₺***'), findsOneWidget);
    final digits = RegExp(r'₺\d');
    for (final w in t.widgetList<Text>(find.byType(Text))) {
      expect(digits.hasMatch(w.data ?? ''), isFalse, reason: w.data);
    }
  });

  testWidgets('no overflow with installments and movements at 320×640, 1.6x', (
    t,
  ) async {
    final p1 = purchaseRow(
      'p1',
      card: 'max',
      note: 'Çok uzun bir taksitli alışveriş başlığı',
      total: 123456789,
      count: 12,
      date: DateTime(2026, 11, 10),
    );
    await pump(
      t,
      initial: 'max',
      size: const Size(320, 640),
      textScale: 1.6,
      purchases: [p1],
      items: [
        for (var i = 0; i < 12; i++)
          mv(
            'p1_$i',
            kind: 'expense',
            amount: 10288065,
            date: DateTime(2026, 11 + i, 25),
            note: 'Çok uzun bir taksitli alışveriş başlığı',
            category: 'diger',
            card: 'max',
            purchase: 'p1',
            installmentNo: i + 1,
          ),
        mv(
          'm1',
          kind: 'expense',
          amount: 99999999,
          date: DateTime(2026, 11, 30),
          note: 'Çok uzun bir market alışverişi başlığı',
          category: 'market',
          card: 'max',
        ),
      ],
    );
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'panel motion collapses and switches cleanly under reduced motion',
    (t) async {
      final p1 = purchaseRow(
        'p1',
        card: 'max',
        note: 'Televizyon',
        total: 600000,
        count: 6,
        date: DateTime(2026, 11, 10),
      );
      await pump(
        t,
        reduceMotion: true,
        purchases: [p1],
        items: sixInstallments(firstCut: DateTime(2026, 11, 25)),
      );
      // Select Maximum: new sections appear at zero elapsed time (zero-ms pumps
      // flush StreamProvider microtasks without advancing any animation clock).
      await t.tap(find.text('Maximum'));
      await t.pump();
      await t.pump();
      await t.pump();
      expect(find.text('Harcama ekle'), findsOneWidget);
      expect(find.text('Süren taksitler'), findsOneWidget);
      expect(find.text('Bu karttan'), findsOneWidget);
      for (final label in ['Harcama ekle', 'Süren taksitler', 'Bu karttan']) {
        expect(
          find.ancestor(
            of: find.text(label),
            matching: find.byType(WaveMember),
          ),
          findsOneWidget,
          reason: '$label joins the entrance wave',
        );
      }

      // Switch to Bonus (no ongoing installments): Süren taksitler disappears immediately.
      await t.tap(find.bySemanticsLabel('Bonus kartı'));
      await t.pump();
      expect(find.text('Süren taksitler'), findsNothing);
      expect(find.text('Bu ay bu karttan hareket yok.'), findsOneWidget);

      // Deselect card: panel closes immediately under reduced motion.
      await t.tap(find.text('Bonus'));
      await t.pump();
      expect(find.text('Harcama ekle'), findsNothing);
      expect(find.text('Bu karttan'), findsNothing);
    },
  );
  testWidgets('enter saves the card form', (t) async {
    await pump(t);
    await openForm(t);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(find.text('Kart adını yaz.'), findsOneWidget);
  });

  testWidgets('enter saves the card debt form', (t) async {
    await pump(t, initial: 'max');
    await t.ensureVisible(find.text('Borcu düzelt'));
    await t.pumpAndSettle();
    await t.tap(find.text('Borcu düzelt'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, '10.000');
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(repo.calls, ['correctDebt max 1000000']);
  });
}
