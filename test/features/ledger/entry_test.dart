import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/domain/year_month.dart';
import 'package:melfi/features/budget/budget_model.dart';
import 'package:melfi/features/ledger/calendar.dart';
import 'package:melfi/features/ledger/entry_parts.dart';
import 'package:melfi/features/ledger/entry_sheet.dart';
import 'package:melfi/features/ledger/ledger_model.dart';
import 'package:melfi/features/moves/moves_screen.dart';
import 'package:melfi/features/wallet/wallet_model.dart';

import '../../support/haptics.dart';
import '../../support/ledger.dart';
import '../../support/wallet.dart';
import '../../support/l10n.dart';

/// The default wallet, with the card's debt set long before "today".
Wallet openedEarlier() => testWallet(
  accounts: [cashAcc()],
  cards: [cardRow('max', name: 'Maximum', opened: DateTime(2026, 1, 1, 9))],
  settings: const {defaultPaymentKey: 'card:max'},
);

void main() {
  late FakeMoves moves;
  late FakeCategories categories;

  Future<void> openSheet(
    WidgetTester t, {
    SheetPage? page,
    FakeMoves? fakeMoves,
    FakeCategories? fakeCategories,
    Wallet? wallet,
    AppPrefs prefs = const AppPrefs(),
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    moves = fakeMoves ?? FakeMoves();
    categories = fakeCategories ?? FakeCategories();
    await t.pumpWidget(
      ProviderScope(
        overrides: ledgerOverrides(
          prefs: prefs,
          wallet: wallet,
          moves: moves,
          categories: categories,
        ),
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: ToastHost(child: app!),
          ),
          home: Scaffold(
            body: Center(
              child: Builder(
                builder: (context) => MButton(
                  label: 'Aç',
                  onPressed: () =>
                      showMelfiSheet<void>(context, page ?? entryPage()),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Aç'));
    await t.pumpAndSettle();
  }

  Finder keypadKey(String key) =>
      find.descendant(of: find.byType(Keypad), matching: find.text(key));

  Finder installmentOption(String label) => find.descendant(
    of: find.bySemanticsLabel('Taksit sayısı'),
    matching: find.text(label),
  );

  Future<void> tapKeys(WidgetTester t, List<String> keys) async {
    for (final k in keys) {
      final finder = k == 'del' ? find.bySemanticsLabel('Sil') : keypadKey(k);
      await t.ensureVisible(finder);
      await t.tap(finder);
      await t.pump();
    }
  }

  Finder noteField() => find.descendant(
    of: find.byWidgetPredicate((w) => w is MTextField && w.label == 'Not'),
    matching: find.byType(TextField),
  );

  bool isSelected(WidgetTester t, String label) {
    final node = t.getSemantics(find.bySemanticsLabel(label));
    return node.flagsCollection.isSelected.toBoolOrNull() ?? false;
  }

  Future<void> withSemantics(
    WidgetTester t,
    Future<void> Function() body,
  ) async {
    final sem = t.ensureSemantics();
    try {
      await body();
    } finally {
      sem.dispose();
    }
  }

  testWidgets('opens as an expense with the default payment', (t) async {
    await withSemantics(t, () async {
      await openSheet(t);

      expect(find.bySemanticsLabel('Hareket ekle'), findsOneWidget);
      expect(find.bySemanticsLabel('Tür'), findsOneWidget);
      expect(t.getSemantics(noteField()).label, 'Not\nNot: migros, kahve…');
      expect(find.text('Not'), findsNothing);
      expect(t.getSize(noteField()).height, 42);
      expect(isSelected(t, 'Gider'), isTrue);
      expect(isSelected(t, 'Maximum'), isTrue);
      expect(isSelected(t, 'Maaş hesabı'), isFalse);
      expect(find.text('Neyle ödedin?'), findsOneWidget);
      expect(find.text('••4821'), findsOneWidget);
      expect(find.text('Tutar gir'), findsOneWidget);

      await t.tap(find.text('Tutar gir'));
      await t.pumpAndSettle();
      expect(moves.calls, isEmpty);
    });
  });

  testWidgets('keypad builds the amount', (t) async {
    await openSheet(t);

    await tapKeys(t, ['4', '5', '0']);
    expect(find.text('₺450'), findsOneWidget);
    expect(find.text('Kaydet · ₺450'), findsOneWidget);

    await tapKeys(t, [',', '5']);
    expect(find.text('₺450,5'), findsOneWidget);
    expect(find.text('Kaydet · ₺450,50'), findsOneWidget);

    await tapKeys(t, ['del']);
    expect(find.text('₺450,'), findsOneWidget);
    expect(find.text('Kaydet · ₺450'), findsOneWidget);
  });

  testWidgets(
    'hardware digits type the amount but not while the note has focus',
    (t) async {
      await openSheet(t);

      await t.sendKeyEvent(LogicalKeyboardKey.digit4);
      await t.sendKeyEvent(LogicalKeyboardKey.digit5);
      await t.sendKeyEvent(LogicalKeyboardKey.period);
      await t.sendKeyEvent(LogicalKeyboardKey.digit2);
      await t.pump();
      expect(find.text('₺45,2'), findsOneWidget);

      await t.sendKeyEvent(LogicalKeyboardKey.backspace);
      await t.pump();
      expect(find.text('₺45,'), findsOneWidget);

      await t.tap(noteField());
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.digit9);
      await t.pump();
      expect(find.text('₺45,'), findsOneWidget);

      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.digit7);
      await t.pump();
      expect(find.text('₺45,7'), findsOneWidget);
    },
  );

  testWidgets('the note picks the category and says so', (t) async {
    await withSemantics(t, () async {
      await openSheet(t);

      await t.enterText(noteField(), 'Migros');
      await t.pump();

      expect(isSelected(t, 'Market'), isTrue);
      expect(find.text('Nottan seçildi'), findsOneWidget);
    });
  });

  testWidgets('a manual pick wins over the note', (t) async {
    await withSemantics(t, () async {
      await openSheet(t);

      await t.tap(find.text('Yemek'));
      await t.pump();
      await t.enterText(noteField(), 'migros');
      await t.pump();

      expect(isSelected(t, 'Yemek'), isTrue);
      expect(isSelected(t, 'Market'), isFalse);
      expect(find.text('Nottan seçildi'), findsNothing);
    });
  });

  testWidgets('saves an expense and offers undo', (t) async {
    await openSheet(t);

    await tapKeys(t, ['4', '5', '0']);
    await t.enterText(noteField(), 'Migros');
    await t.pump();

    await t.ensureVisible(find.text('Kaydet · ₺450'));
    await t.tap(find.text('Kaydet · ₺450'));
    await t.pumpAndSettle();

    expect(moves.calls, [
      'add expense 45000 2026-11-30 Migros market card:max 1',
    ]);
    expect(find.byKey(const Key('sheet')), findsNothing);
    expect(find.text('Gider kaydedildi · ₺450'), findsOneWidget);

    await t.tap(find.text('Geri al'));
    await t.pumpAndSettle();
    expect(moves.calls.last, 'remove move:new');
  });

  testWidgets(
    'income lists accounts only and starts on the first bank account',
    (t) async {
      await withSemantics(t, () async {
        await openSheet(t, page: entryPage(kind: EntryKind.income));

        expect(isSelected(t, 'Gelir'), isTrue);
        expect(find.text('Nereye geldi?'), findsOneWidget);
        expect(find.text('Maximum'), findsNothing);
        expect(find.text('Maaş hesabı'), findsOneWidget);
        expect(find.text('Nakit'), findsOneWidget);
        expect(isSelected(t, 'Maaş hesabı'), isTrue);
        expect(isSelected(t, 'Maaş'), isTrue);

        await tapKeys(t, ['4', '2', '0', '0', '0']);
        await t.ensureVisible(find.text('Kaydet · ₺42.000'));
        await t.tap(find.text('Kaydet · ₺42.000'));
        await t.pumpAndSettle();

        expect(moves.calls, [
          'add income 4200000 2026-11-30 - maas account:is 1',
        ]);
        expect(find.text('Gelir kaydedildi · ₺42.000'), findsOneWidget);
      });
    },
  );

  testWidgets('income default honours an account default', (t) async {
    await withSemantics(t, () async {
      await openSheet(
        t,
        page: entryPage(kind: EntryKind.income),
        wallet: testWallet(
          accounts: [
            cashAcc(),
            acc('is', name: 'Maaş hesabı', bank: 'İş Bankası'),
          ],
          settings: {defaultPaymentKey: 'account:$cashAccountId'},
        ),
      );
      expect(isSelected(t, 'Nakit'), isTrue);
      expect(isSelected(t, 'Maaş hesabı'), isFalse);
    });
  });

  testWidgets('income default falls back to Nakit without bank accounts', (
    t,
  ) async {
    await withSemantics(t, () async {
      await openSheet(
        t,
        page: entryPage(kind: EntryKind.income),
        wallet: testWallet(
          accounts: [cashAcc()],
          cards: [cardRow('max', name: 'Maximum')],
          settings: const {defaultPaymentKey: 'card:max'},
        ),
      );
      expect(isSelected(t, 'Nakit'), isTrue);
    });
  });

  testWidgets('switching to Gelir resets category and payment', (t) async {
    await withSemantics(t, () async {
      await openSheet(t);

      await t.tap(find.text('Yemek'));
      await t.pump();
      expect(isSelected(t, 'Yemek'), isTrue);
      expect(isSelected(t, 'Maximum'), isTrue);

      await t.tap(find.text('Gelir'));
      await t.pumpAndSettle();

      expect(find.text('Nereye geldi?'), findsOneWidget);
      expect(find.text('Maximum'), findsNothing);
      expect(isSelected(t, 'Maaş hesabı'), isTrue);
      expect(isSelected(t, 'Maaş'), isTrue);

      await t.tap(find.text('Gider'));
      await t.pumpAndSettle();

      expect(isSelected(t, 'Maximum'), isTrue);
      expect(isSelected(t, 'Market'), isTrue);
      expect(isSelected(t, 'Yemek'), isFalse);
    });
  });

  testWidgets(
    'Yeni opens the category editor and comes back with it selected',
    (t) async {
      await withSemantics(t, () async {
        final fakeCats = FakeCategories();
        fakeCats.delay = () async {
          fakeCats.setCategories([
            ...sampleCategories,
            catRow('new', name: 'Kahveci', icon: 'coffee', order: 3),
          ]);
        };
        await openSheet(t, fakeCategories: fakeCats);

        await t.ensureVisible(find.text('Yeni'));
        await t.tap(find.text('Yeni'));
        await t.pumpAndSettle();

        expect(find.text('Yeni gider kategorisi'), findsOneWidget);
        final nameField = find.descendant(
          of: find.widgetWithText(MTextField, 'Ad'),
          matching: find.byType(TextField),
        );
        await t.enterText(nameField, 'Kahveci');
        await t.ensureVisible(find.text('Kaydet'));
        await t.tap(find.text('Kaydet'));
        await t.pumpAndSettle();

        expect(find.text('Kahveci'), findsOneWidget);
        expect(isSelected(t, 'Kahveci'), isTrue);

        // Selected as manual: typing 'migros' keeps Kahveci selected.
        await t.enterText(noteField(), 'migros');
        await t.pump();
        expect(isSelected(t, 'Kahveci'), isTrue);
        expect(find.text('Nottan seçildi'), findsNothing);
      });
    },
  );

  testWidgets('edit opens filled and replaces', (t) async {
    await withSemantics(t, () async {
      final lookup = LedgerLookup(
        categories: {for (final c in sampleCategories) c.id: c},
        names: {cashAccountId: 'Nakit', 'is': 'Maaş hesabı', 'max': 'Maximum'},
        purchases: const {},
      );
      final view = moveView(
        l10nTr,
        mv(
          'm1',
          amount: 45000,
          date: DateTime(2026, 11, 20),
          note: 'Migros',
          category: 'yemek',
          card: 'max',
        ),
        lookup,
      );
      final edit = EntryEdit.fromView(view);

      await openSheet(t, page: entryPage(editing: edit));

      expect(find.bySemanticsLabel('Hareketi düzenle'), findsOneWidget);
      expect(find.text('₺450'), findsOneWidget);
      expect(find.text('Kaydet · ₺450'), findsOneWidget);
      expect(isSelected(t, 'Yemek'), isTrue);
      expect(find.text('Nottan seçildi'), findsNothing);

      await tapKeys(t, ['del', '5']); // 450 -> 45 -> 455
      await t.ensureVisible(find.text('Kaydet · ₺455'));
      await t.tap(find.text('Kaydet · ₺455'));
      await t.pumpAndSettle();

      expect(moves.calls, [
        'replace move:m1 expense 45500 2026-11-20 Migros yemek card:max 1',
      ]);
      expect(find.text('Değişiklik kaydedildi'), findsOneWidget);

      await t.tap(find.text('Geri al'));
      await t.pumpAndSettle();
      expect(moves.calls.last, 'undoReplace move:new move:m1');
    });
  });

  testWidgets(
    'editing an installment purchase shows the note and uses PurchaseRef',
    (t) async {
      final p = purchaseRow(
        'p1',
        card: 'max',
        category: 'market',
        note: 'Telefon',
        total: 600000,
        count: 6,
        date: DateTime(2026, 11, 10),
      );
      final lookup = LedgerLookup(
        categories: {for (final c in sampleCategories) c.id: c},
        names: {cashAccountId: 'Nakit', 'is': 'Maaş hesabı', 'max': 'Maximum'},
        purchases: {'p1': p},
      );
      final instView = moveView(
        l10nTr,
        mv(
          'm2',
          amount: 100000,
          date: DateTime(2026, 11, 25),
          note: 'Telefon',
          category: 'market',
          card: 'max',
          purchase: 'p1',
          installmentNo: 1,
        ),
        lookup,
      );
      final edit = EntryEdit.fromView(instView);
      expect(edit.ref, const PurchaseRef('p1'));
      expect(edit.amountKurus, 600000);
      expect(edit.date, DateTime(2026, 11, 10));
      expect(edit.installments, 6);

      await openSheet(t, page: entryPage(editing: edit));
      expect(
        find.text('Değişiklik alışverişin 6 taksidine birden uygulanır.'),
        findsOneWidget,
      );
      expect(find.text('₺6.000'), findsOneWidget);

      await t.ensureVisible(find.text('Kaydet · ₺6.000'));
      await t.tap(find.text('Kaydet · ₺6.000'));
      await t.pumpAndSettle();

      expect(moves.calls, [
        'replace purchase:p1 expense 600000 2026-11-10 Telefon market card:max 6',
      ]);
    },
  );

  testWidgets(
    'hidden amounts: edit shows ₺*** and an untouched save keeps the amount',
    (t) async {
      final edit = EntryEdit(
        ref: const MoveRef('m1'),
        kind: EntryKind.expense,
        amountKurus: 45000,
        date: DateTime(2026, 11, 20),
        note: 'Migros',
        categoryId: 'market',
        payment: const PaymentRef(PaymentKind.card, 'max'),
      );

      await openSheet(
        t,
        page: entryPage(editing: edit),
        prefs: const AppPrefs(hideAmounts: true),
      );

      expect(find.text('₺***'), findsWidgets);
      expect(find.text('Kaydet · ₺***'), findsOneWidget);
      expect(find.textContaining('450'), findsNothing);

      await t.ensureVisible(find.text('Kaydet · ₺***'));
      await t.tap(find.text('Kaydet · ₺***'));
      await t.pumpAndSettle();

      expect(moves.calls, [
        'replace move:m1 expense 45000 2026-11-20 Migros market card:max 1',
      ]);
    },
  );

  testWidgets('hidden amounts: first key while editing starts a new amount', (
    t,
  ) async {
    final edit = EntryEdit(
      ref: const MoveRef('m1'),
      kind: EntryKind.expense,
      amountKurus: 45000,
      date: DateTime(2026, 11, 20),
      categoryId: 'market',
      payment: const PaymentRef(PaymentKind.card, 'max'),
    );

    await openSheet(
      t,
      page: entryPage(editing: edit),
      prefs: const AppPrefs(hideAmounts: true),
    );

    await tapKeys(t, ['9', '0']);
    expect(find.text('₺90'), findsOneWidget);
    expect(find.text('Kaydet · ₺90'), findsOneWidget);
  });

  testWidgets('hidden amounts: tiles and the toast show no digit', (t) async {
    await openSheet(
      t,
      prefs: const AppPrefs(hideAmounts: true),
      wallet: testWallet(
        accounts: [
          cashAcc(balance: 125000),
          acc('is', name: 'Maaş hesabı', bank: 'İş Bankası', balance: 850000),
        ],
        cards: [cardRow('max', name: 'Maximum', last4: '4821')],
        settings: const {defaultPaymentKey: 'card:max'},
      ),
    );

    expect(find.text('₺***'), findsNWidgets(2));
    expect(find.textContaining('8.500'), findsNothing);
    expect(find.textContaining('1.250'), findsNothing);

    await tapKeys(t, ['4', '5', '0']);
    await t.ensureVisible(find.textContaining('Kaydet'));
    await t.tap(find.textContaining('Kaydet'));
    await t.pumpAndSettle();

    expect(find.text('Gider kaydedildi · ₺***'), findsOneWidget);
  });

  group('the budget in the save toast', () {
    /// Market has a ₺[limit] limit and ₺200 spent already this month.
    Future<void> openWithBudget(
      WidgetTester t, {
      int? limit = 100000,
      AppPrefs prefs = const AppPrefs(),
      bool watched = true,
    }) async {
      await openSheet(
        t,
        prefs: prefs,
        fakeMoves: FakeMoves(
          moves: [
            mv(
              'old',
              amount: 20000,
              date: DateTime(2026, 11, 10),
              category: 'market',
              card: 'max',
            ),
          ],
        ),
        fakeCategories: FakeCategories(
          categories: [
            for (final c in sampleCategories)
              c.id == 'market'
                  ? c.copyWith(monthlyLimitKurus: Value(limit))
                  : c,
          ],
        ),
      );
      // Özet keeps the month's budget read while the app runs.
      if (watched) {
        ProviderScope.containerOf(t.element(find.byType(Scaffold).first))
            .listen(budgetProvider(YearMonth(2026, 11)), (_, _) {});
      }
      await t.pumpAndSettle();
    }

    Future<void> save(WidgetTester t, List<String> keys, {String? note}) async {
      await tapKeys(t, keys);
      if (note != null) {
        await t.enterText(noteField(), note);
        await t.pump();
      }
      await t.ensureVisible(find.textContaining('Kaydet'));
      await t.tap(find.textContaining('Kaydet'));
      await t.pumpAndSettle();
    }

    testWidgets('an expense names what is left of its budget', (t) async {
      await openWithBudget(t);
      await save(t, ['4', '5', '0'], note: 'Migros');
      expect(
        find.text('Migros eklendi · Market bütçesinde ₺350 kaldı'),
        findsOneWidget,
      );
    });

    testWidgets('an expense over its budget says by how much', (t) async {
      await openWithBudget(t, limit: 50000);
      await save(t, ['4', '5', '0'], note: 'Migros');
      expect(
        find.text('Migros eklendi · Market bütçesi ₺150 aştı'),
        findsOneWidget,
      );
    });

    testWidgets('without a note the category names it', (t) async {
      await openWithBudget(t);
      await save(t, ['1', '0']);
      expect(
        find.text('Market eklendi · Market bütçesinde ₺790 kaldı'),
        findsOneWidget,
      );
    });

    testWidgets('the clause shows when no screen reads the budget', (t) async {
      await openWithBudget(t, watched: false);
      await save(t, ['4', '5', '0'], note: 'Migros');
      expect(
        find.text('Migros eklendi · Market bütçesinde ₺350 kaldı'),
        findsOneWidget,
      );
    });

    testWidgets('no limit, no budget clause', (t) async {
      await openWithBudget(t, limit: null);
      await save(t, ['4', '5', '0'], note: 'Migros');
      expect(find.text('Gider kaydedildi · ₺450'), findsOneWidget);
    });

    testWidgets('the installment note still wins', (t) async {
      await openWithBudget(t);
      await tapKeys(t, ['1', '0', '0', '0']);
      await t.tap(installmentOption('3'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Kaydet · ₺1.000'));
      await t.tap(find.text('Kaydet · ₺1.000'));
      await t.pumpAndSettle();
      expect(
        find.text('İlk taksit Aralık ekstresine yansıyacak'),
        findsOneWidget,
      );
    });

    testWidgets('an installment purchase counts its first part', (t) async {
      await openWithBudget(t);
      // Before the 25th cut: the first part falls in November.
      await t.tap(find.bySemanticsLabel('Tarih seç'));
      await t.pumpAndSettle();
      await t.tap(find.text('20'));
      await t.pumpAndSettle();
      await tapKeys(t, ['1', '0', '0', '0']);
      await t.tap(installmentOption('3'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Kaydet · ₺1.000'));
      await t.tap(find.text('Kaydet · ₺1.000'));
      await t.pumpAndSettle();
      expect(
        find.text('Market eklendi · Market bütçesinde ₺466,66 kaldı'),
        findsOneWidget,
      );
    });

    testWidgets('hidden amounts show no digit', (t) async {
      await openWithBudget(t, prefs: const AppPrefs(hideAmounts: true));
      await save(t, ['4', '5', '0'], note: 'Migros');
      expect(
        find.text('Migros eklendi · Market bütçesinde ₺*** kaldı'),
        findsOneWidget,
      );
    });
  });

  testWidgets('double tap on Kaydet saves once', (t) async {
    final gate = Completer<void>();
    final fake = FakeMoves()..delay = () => gate.future;
    await openSheet(t, fakeMoves: fake);

    await tapKeys(t, ['1', '0', '0']);
    final save = find.text('Kaydet · ₺100');
    await t.ensureVisible(save);
    await t.tap(save);
    await t.pump();
    await t.tap(save, warnIfMissed: false);
    await t.pump();
    gate.complete();
    await t.pumpAndSettle();

    expect(fake.calls.where((c) => c.startsWith('add')), hasLength(1));
  });

  testWidgets('a failed save keeps the sheet open and says Kaydedilemedi.', (
    t,
  ) async {
    final fake = FakeMoves()..delay = () => Future<void>.error(StateError('x'));
    await openSheet(t, fakeMoves: fake);

    await tapKeys(t, ['1', '0', '0']);
    await t.ensureVisible(find.text('Kaydet · ₺100'));
    await t.tap(find.text('Kaydet · ₺100'));
    await t.pumpAndSettle();

    expect(find.byKey(const Key('sheet')), findsOneWidget);
    expect(find.text('Kaydedilemedi.'), findsOneWidget);
    expect(find.text('Geri al'), findsNothing);
  });

  testWidgets('closing while it saves still shows the toast', (t) async {
    final gate = Completer<void>();
    final fake = FakeMoves()..delay = () => gate.future;
    await openSheet(t, fakeMoves: fake);

    await tapKeys(t, ['1', '0', '0']);
    await t.ensureVisible(find.text('Kaydet · ₺100'));
    await t.tap(find.text('Kaydet · ₺100'));
    await t.pump();

    // Tap the scrim above the sheet to dismiss while the write is in flight.
    await t.tapAt(const Offset(195, 20));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sheet')), findsNothing);

    gate.complete();
    await t.pumpAndSettle();

    expect(t.takeException(), isNull);
    expect(find.text('Gider kaydedildi · ₺100'), findsOneWidget);
    await t.tap(find.text('Geri al'));
    await t.pumpAndSettle();
    expect(fake.calls.last, 'remove move:new');
  });

  testWidgets('the + on Hareketler opens the expense form', (t) async {
    await withSemantics(t, () async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);

      await t.pumpWidget(
        ProviderScope(
          overrides: ledgerOverrides(),
          child: MaterialApp(
            theme: buildTheme(Brightness.light),
            builder: (context, app) => ToastHost(child: app!),
            home: const Scaffold(body: MovesScreen()),
          ),
        ),
      );
      await t.pumpAndSettle();

      await t.tap(find.bySemanticsLabel('Hareket ekle'));
      await t.pumpAndSettle();

      final sheet = find.byKey(const Key('sheet'));
      expect(sheet, findsOneWidget);
      final giderNode = t.getSemantics(
        find.descendant(of: sheet, matching: find.bySemanticsLabel('Gider')),
      );
      expect(giderNode.flagsCollection.isSelected.toBoolOrNull(), isTrue);
      expect(find.text('Neyle ödedin?'), findsOneWidget);
    });
  });

  testWidgets('adding offers the repeat button', (t) async {
    await openSheet(t);
    expect(find.bySemanticsLabel('Tekrarlayan yap'), findsOneWidget);
  });

  testWidgets('Nottan seçildi sits at the right edge', (t) async {
    await openSheet(t, size: const Size(600, 844));
    await t.enterText(noteField(), 'Migros');
    await t.pump();

    final sheetRight = t.getTopRight(find.byKey(const Key('sheet'))).dx;
    final labelRight = t.getTopRight(find.text('Nottan seçildi')).dx;
    expect(labelRight, closeTo(sheetRight - 20, 1));
  });

  testWidgets('explicit payment preselects that tile', (t) async {
    await withSemantics(t, () async {
      await openSheet(
        t,
        page: entryPage(payment: const PaymentRef(PaymentKind.account, 'is')),
      );
      expect(isSelected(t, 'Maaş hesabı'), isTrue);
      expect(isSelected(t, 'Maximum'), isFalse);
    });
  });

  testWidgets('pushed entry page pops cleanly on back', (t) async {
    final root = SheetPage(
      title: 'Ayrıntı',
      builder: (context) => MButton(
        label: 'Düzenle',
        onPressed: () => SheetController.of(context).push(entryPage()),
      ),
    );
    await openSheet(t, page: root);
    await t.tap(find.text('Düzenle'));
    await t.pumpAndSettle();
    expect(find.text('Neyle ödedin?'), findsOneWidget);

    await t.tap(find.byKey(const Key('sheetBack')));
    await t.pumpAndSettle();
    expect(find.text('Ayrıntı'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('no overflow at 320×640, text scale 1.6', (t) async {
    final long = 'Uzun ad denemesi '.padRight(40, 'x');
    await openSheet(
      t,
      size: const Size(320, 640),
      textScale: 1.6,
      wallet: testWallet(
        accounts: [
          cashAcc(balance: 999999999),
          acc('is', name: long, bank: long, balance: -999999999),
        ],
        cards: [cardRow('max', name: long, last4: '4821')],
        settings: const {defaultPaymentKey: 'card:max'},
      ),
      fakeCategories: FakeCategories(
        categories: [
          catRow(
            'market',
            name: long,
            icon: 'shopping-cart',
            keywords: const ['migros'],
            order: 0,
          ),
          catRow(
            'diger',
            name: 'Diğer',
            icon: 'ellipsis',
            fallback: true,
            order: 1,
          ),
        ],
      ),
    );
    expect(t.takeException(), isNull);

    await tapKeys(t, ['9', '9', '9', '9', '9', '9', '9', ',', '9', '9']);
    await t.enterText(noteField(), 'migros');
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('the date button opens the calendar and picking closes it', (
    t,
  ) async {
    await openSheet(t);

    final dateButton = find.bySemanticsLabel('Tarih seç');
    expect(dateButton, findsOneWidget);
    expect(find.text('Bugün'), findsOneWidget);
    expect(find.byType(Keypad), findsOneWidget);
    expect(find.byType(MonthCalendar), findsNothing);

    await t.tap(dateButton);
    await t.pumpAndSettle();

    expect(find.byType(MonthCalendar), findsOneWidget);
    expect(find.byType(CategoryStrip), findsNothing);
    expect(find.byType(PaymentStrip), findsNothing);
    expect(find.text('Taksit'), findsNothing);
    expect(find.byType(Keypad), findsNothing);

    // Tapping the date button again toggles the calendar closed.
    await t.tap(dateButton);
    await t.pumpAndSettle();
    expect(find.byType(MonthCalendar), findsNothing);
    expect(find.byType(Keypad), findsOneWidget);

    await t.tap(dateButton);
    await t.pumpAndSettle();
    await t.tap(find.text('28'));
    await t.pumpAndSettle();

    expect(find.byType(MonthCalendar), findsNothing);
    expect(find.text('28 Kas'), findsOneWidget);
    expect(find.byType(Keypad), findsOneWidget);
  });

  testWidgets('Dün labels the date', (t) async {
    await openSheet(t);

    await t.tap(find.bySemanticsLabel('Tarih seç'));
    await t.pumpAndSettle();
    await t.tap(find.text('Dün'));
    await t.pumpAndSettle();

    expect(find.byType(MonthCalendar), findsNothing);
    expect(find.text('Dün'), findsOneWidget);
  });

  testWidgets('a past-year date shows the year', (t) async {
    await openSheet(t);

    await t.tap(find.bySemanticsLabel('Tarih seç'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Önceki yıl'));
    await t.pump();
    await t.tap(find.bySemanticsLabel('Sonraki ay'));
    await t.pump();
    expect(find.text('Aralık 2025'), findsOneWidget);

    await t.tap(find.text('5'));
    await t.pumpAndSettle();

    expect(find.text('5 Ara 2025'), findsOneWidget);
  });

  testWidgets('the picked date is saved', (t) async {
    await openSheet(t);

    await tapKeys(t, ['4', '5', '0']);
    await t.tap(find.bySemanticsLabel('Tarih seç'));
    await t.pumpAndSettle();
    await t.tap(find.text('28'));
    await t.pumpAndSettle();

    await t.ensureVisible(find.text('Kaydet · ₺450'));
    await t.tap(find.text('Kaydet · ₺450'));
    await t.pumpAndSettle();

    expect(moves.calls, ['add expense 45000 2026-11-28 - market card:max 1']);
  });

  testWidgets('installments appear only for a card expense', (t) async {
    await openSheet(t);

    expect(find.text('Taksit'), findsOneWidget);
    expect(find.bySemanticsLabel('Taksit sayısı'), findsOneWidget);
    expect(find.text('Tek çekim'), findsOneWidget);

    await t.tap(find.text('Maaş hesabı'));
    await t.pumpAndSettle();
    expect(find.text('Taksit'), findsNothing);
    expect(find.bySemanticsLabel('Taksit sayısı'), findsNothing);

    await t.tap(find.text('Maximum'));
    await t.pumpAndSettle();
    expect(find.text('Taksit'), findsOneWidget);

    await t.tap(find.text('Gelir'));
    await t.pumpAndSettle();
    expect(find.text('Taksit'), findsNothing);
  });

  testWidgets('six installments save with the count', (t) async {
    await openSheet(t);

    await tapKeys(t, ['6', '0', '0']);
    await t.tap(installmentOption('6'));
    await t.pumpAndSettle();

    await t.ensureVisible(find.text('Kaydet · ₺600'));
    await t.tap(find.text('Kaydet · ₺600'));
    await t.pumpAndSettle();

    expect(moves.calls, ['add expense 60000 2026-11-30 - market card:max 6']);
    await t.tap(find.text('Geri al'));
    await t.pumpAndSettle();
    expect(moves.calls.last, 'remove purchase:new');
  });

  testWidgets('the note shows the split and the first statement', (t) async {
    await openSheet(t, size: const Size(600, 844));

    await t.tap(installmentOption('3'));
    await t.pumpAndSettle();
    expect(
      find.text('3 taksit · ilk taksit 25 Ara ekstresinde'),
      findsOneWidget,
    );

    await tapKeys(t, ['1', '0', '0', '0']);
    const note = '3 × ₺333,33 · ilk taksit 25 Ara ekstresinde';
    expect(find.text(note), findsOneWidget);

    final sheetRight = t.getTopRight(find.byKey(const Key('sheet'))).dx;
    final noteRight = t.getTopRight(find.text(note)).dx;
    expect(noteRight, closeTo(sheetRight - 20, 1));
  });

  testWidgets('a first installment next month says so', (t) async {
    await openSheet(t);

    await tapKeys(t, ['1', '0', '0', '0']);
    await t.tap(installmentOption('3'));
    await t.pumpAndSettle();

    await t.ensureVisible(find.text('Kaydet · ₺1.000'));
    await t.tap(find.text('Kaydet · ₺1.000'));
    await t.pumpAndSettle();

    expect(
      find.text('İlk taksit Aralık ekstresine yansıyacak'),
      findsOneWidget,
    );
  });

  testWidgets('a purchase before the cut keeps the usual toast', (t) async {
    await openSheet(t);

    await t.tap(find.bySemanticsLabel('Tarih seç'));
    await t.pumpAndSettle();
    await t.tap(find.text('20'));
    await t.pumpAndSettle();

    await tapKeys(t, ['1', '0', '0', '0']);
    await t.tap(installmentOption('3'));
    await t.pumpAndSettle();

    await t.ensureVisible(find.text('Kaydet · ₺1.000'));
    await t.tap(find.text('Kaydet · ₺1.000'));
    await t.pumpAndSettle();

    expect(find.text('Gider kaydedildi · ₺1.000'), findsOneWidget);
  });

  testWidgets(
    'a past-month purchase whose first cut already passed keeps usual toast',
    (t) async {
      await openSheet(t, wallet: openedEarlier());

      await t.tap(find.bySemanticsLabel('Tarih seç'));
      await t.pumpAndSettle();
      await t.tap(find.bySemanticsLabel('Önceki ay'));
      await t.pump();
      await t.tap(find.text('28'));
      await t.pumpAndSettle();

      await tapKeys(t, ['1', '0', '0', '0']);
      await t.tap(installmentOption('3'));
      await t.pumpAndSettle();

      await t.ensureVisible(find.text('Kaydet · ₺1.000'));
      await t.tap(find.text('Kaydet · ₺1.000'));
      await t.pumpAndSettle();

      expect(find.text('Gider kaydedildi · ₺1.000'), findsOneWidget);
    },
  );

  testWidgets('a card purchase from before the debt was set says it is not '
      'added', (t) async {
    // The card's debt was set on 1 November.
    await openSheet(t);

    await t.tap(find.bySemanticsLabel('Tarih seç'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Önceki ay'));
    await t.pump();
    await t.tap(find.text('28'));
    await t.pumpAndSettle();

    await tapKeys(t, ['1', '0', '0', '0']);
    await t.tap(installmentOption('3'));
    await t.pumpAndSettle();

    await t.ensureVisible(find.text('Kaydet · ₺1.000'));
    await t.tap(find.text('Kaydet · ₺1.000'));
    await t.pumpAndSettle();

    expect(
      find.text(
        'Kaydedildi. Alım tarihi kartın borcunu girdiğin günden '
        '(1 Kasım 2026) önce, bu yüzden borca eklenmedi.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('Diğer steps between 2 and 36', (t) async {
    await withSemantics(t, () async {
      await openSheet(t);

      await t.tap(installmentOption('Diğer'));
      await t.pumpAndSettle();

      final minus = find.bySemanticsLabel('Bir taksit az');
      final plus = find.bySemanticsLabel('Bir taksit fazla');
      expect(find.text('4 taksit'), findsOneWidget);
      expect(minus, findsOneWidget);
      expect(plus, findsOneWidget);

      await t.tap(minus);
      await t.pump();
      expect(find.text('3 taksit'), findsOneWidget);
      await t.tap(minus);
      await t.pump();
      expect(find.text('2 taksit'), findsOneWidget);
      expect(
        t.getSemantics(minus).flagsCollection.isEnabled.toBoolOrNull(),
        isFalse,
      );
      await t.tap(minus);
      await t.pump();
      expect(find.text('2 taksit'), findsOneWidget);

      for (var i = 2; i < 36; i++) {
        await t.tap(plus);
        await t.pump();
      }
      expect(find.text('36 taksit'), findsOneWidget);
      expect(
        t.getSemantics(plus).flagsCollection.isEnabled.toBoolOrNull(),
        isFalse,
      );
      await t.tap(plus);
      await t.pump();
      expect(find.text('36 taksit'), findsOneWidget);

      await tapKeys(t, ['3', '6', '0']);
      await t.ensureVisible(find.text('Kaydet · ₺360'));
      await t.tap(find.text('Kaydet · ₺360'));
      await t.pumpAndSettle();

      expect(moves.calls, [
        'add expense 36000 2026-11-30 - market card:max 36',
      ]);
    });
  });

  testWidgets(
    'editing a non-preset installment count opens Diğer at that count',
    (t) async {
      final edit = EntryEdit(
        ref: const PurchaseRef('p5'),
        kind: EntryKind.expense,
        amountKurus: 500000,
        date: DateTime(2026, 11, 10),
        note: 'Kurs',
        categoryId: 'market',
        payment: const PaymentRef(PaymentKind.card, 'max'),
        installments: 5,
      );
      await openSheet(t, page: entryPage(editing: edit));

      expect(find.text('5 taksit'), findsOneWidget);
      expect(
        find.text('5 × ₺1.000 · ilk taksit 25 Kas ekstresinde'),
        findsOneWidget,
      );
    },
  );

  testWidgets('an account or Gelir resets to Tek', (t) async {
    await openSheet(t);

    await t.tap(installmentOption('6'));
    await t.pumpAndSettle();
    expect(
      find.text('6 taksit · ilk taksit 25 Ara ekstresinde'),
      findsOneWidget,
    );

    await t.tap(find.text('Maaş hesabı'));
    await t.pumpAndSettle();
    expect(find.text('Taksit'), findsNothing);

    await t.tap(find.text('Maximum'));
    await t.pumpAndSettle();
    expect(find.text('Tek çekim'), findsOneWidget);

    await t.tap(installmentOption('Diğer'));
    await t.pumpAndSettle();
    expect(find.text('4 taksit'), findsOneWidget);

    await t.tap(find.text('Gelir'));
    await t.pumpAndSettle();
    await t.tap(find.text('Gider'));
    await t.pumpAndSettle();

    expect(find.text('Tek çekim'), findsOneWidget);
    expect(find.text('4 taksit'), findsNothing);
  });

  testWidgets(
    'hidden amounts: editing an installment purchase hides digits in the note',
    (t) async {
      final edit = EntryEdit(
        ref: const PurchaseRef('p3'),
        kind: EntryKind.expense,
        amountKurus: 300000,
        date: DateTime(2026, 11, 10),
        note: 'Kulaklık',
        categoryId: 'market',
        payment: const PaymentRef(PaymentKind.card, 'max'),
        installments: 3,
      );
      await openSheet(
        t,
        page: entryPage(editing: edit),
        prefs: const AppPrefs(hideAmounts: true),
      );

      expect(
        find.text('3 × ₺*** · ilk taksit 25 Kas ekstresinde'),
        findsOneWidget,
      );
      expect(find.textContaining('1.000'), findsNothing);
    },
  );

  testWidgets(
    'no overflow at 320×640, text scale 1.6 with the calendar open and with Diğer',
    (t) async {
      await openSheet(t, size: const Size(320, 640), textScale: 1.6);
      expect(t.takeException(), isNull);

      await t.ensureVisible(installmentOption('Diğer'));
      await t.tap(installmentOption('Diğer'));
      await t.pumpAndSettle();
      expect(find.text('4 taksit'), findsOneWidget);
      expect(t.takeException(), isNull);

      await tapKeys(t, ['9', '9', '9', '9', '9', '9', '9', ',', '9', '9']);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);

      await t.ensureVisible(find.bySemanticsLabel('Tarih seç'));
      await t.tap(find.bySemanticsLabel('Tarih seç'));
      await t.pumpAndSettle();
      expect(find.byType(MonthCalendar), findsOneWidget);
      expect(t.takeException(), isNull);

      await t.tap(find.bySemanticsLabel('Önceki yıl'));
      await t.pump();
      await t.tap(find.bySemanticsLabel('Sonraki ay'));
      await t.pump();
      await t.tap(find.text('28'));
      await t.pumpAndSettle();
      expect(find.text('28 Ara 2025'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('keys, choices and saving are felt', (t) async {
    final log = recordHaptics(t);
    await openSheet(t);

    await tapKeys(t, ['4', '5']);
    expect(log, ['lightImpact', 'lightImpact']);
    log.clear();

    await t.tap(find.bySemanticsLabel('Yemek'));
    await t.pumpAndSettle();
    expect(log, ['selectionClick']);
    log.clear();

    final save = find.text('Kaydet · ₺45');
    await t.ensureVisible(save);
    await t.tap(save);
    await t.pumpAndSettle();
    expect(log, ['successNotification']);
  });
}
