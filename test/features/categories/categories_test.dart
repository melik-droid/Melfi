import 'package:flutter/services.dart';

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/categories/categories_page.dart';
import 'package:melfi/features/categories/category_form.dart';

import '../../support/haptics.dart';
import '../../support/ledger.dart';

void main() {
  late FakeCategories repo;

  Future<void> openSheet(
    WidgetTester t, {
    required SheetPage page,
    FakeCategories? categories,
    AppPrefs prefs = const AppPrefs(),
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    repo = categories ?? FakeCategories();
    await t.pumpWidget(
      ProviderScope(
        overrides: ledgerOverrides(prefs: prefs, categories: repo),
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
                  onPressed: () => showMelfiSheet<void>(context, page),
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

  Finder nameField() => find.descendant(
    of: find.widgetWithText(MTextField, 'Ad'),
    matching: find.byType(TextField),
  );

  Finder kwField() => find.byWidgetPredicate(
    (w) => w is TextField && w.decoration?.hintText == 'Örn. carrefour',
  );

  testWidgets('the list shows expense categories with keywords, Diğer last', (
    t,
  ) async {
    await openSheet(t, page: categoriesPage());
    expect(find.text('Kategoriler'), findsOneWidget);
    expect(
      find.text(
        'Not alanına bu kelimelerden birini yazınca kategori kendiliğinden seçilir.',
      ),
      findsOneWidget,
    );
    expect(find.text('Market'), findsOneWidget);
    expect(find.text('migros, bim, a101…'), findsOneWidget);
    expect(find.text('Yemek'), findsOneWidget);
    expect(find.text('kahve, yemek, restoran…'), findsOneWidget);
    expect(find.text('Ulaşım'), findsOneWidget);
    expect(find.text('Diğer'), findsOneWidget);
    expect(find.text('Tanıma kelimesi yok'), findsOneWidget);
    expect(find.text('Maaş'), findsNothing);

    final marketY = t.getTopLeft(find.text('Market')).dy;
    final ulasimY = t.getTopLeft(find.text('Ulaşım')).dy;
    final digerY = t.getTopLeft(find.text('Diğer')).dy;
    expect(marketY, lessThan(ulasimY));
    expect(ulasimY, lessThan(digerY));
  });

  testWidgets('Gelir switches the list', (t) async {
    await openSheet(t, page: categoriesPage());
    await t.tap(find.text('Gelir'));
    await t.pumpAndSettle();
    expect(find.text('Maaş'), findsOneWidget);
    expect(find.text('Ek iş'), findsOneWidget);
    expect(find.text('Diğer'), findsOneWidget);
    expect(find.text('Market'), findsNothing);
  });

  testWidgets('a new category saves name, colour, icon and keywords', (
    t,
  ) async {
    await openSheet(t, page: categoriesPage());
    await t.tap(find.text('Yeni kategori'));
    await t.pumpAndSettle();
    expect(find.text('Yeni kategori'), findsOneWidget);

    await t.enterText(nameField(), 'Kahveci');
    await t.tap(find.bySemanticsLabel('Kobalt'));
    await t.pump();
    await t.ensureVisible(find.bySemanticsLabel('Kahve'));
    await t.tap(find.bySemanticsLabel('Kahve'));
    await t.pump();

    await t.ensureVisible(kwField());
    await t.enterText(kwField(), 'kahve');
    await t.tap(find.text('Ekle'));
    await t.pump();

    await t.enterText(kwField(), 'starbucks');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pump();

    await t.ensureVisible(find.text('Kaydet'));
    await t.tap(find.text('Kaydet'));
    await t.pumpAndSettle();

    expect(repo.calls, [
      'add expense|Kahveci|coffee|${0xFF2D5BE3}|kahve,starbucks',
    ]);
    expect(find.text('Kahveci eklendi'), findsOneWidget);

    await t.tap(find.text('Geri al'));
    await t.pumpAndSettle();
    expect(repo.calls.last, 'delete new');
  });

  testWidgets('keywords are lowercased the Turkish way and kept once', (
    t,
  ) async {
    await openSheet(t, page: categoryFormPage());
    await t.ensureVisible(kwField());

    await t.enterText(kwField(), '  İSTANBUL  ');
    await t.tap(find.text('Ekle'));
    await t.pump();

    await t.enterText(kwField(), 'İSTANBUL');
    await t.tap(find.text('Ekle'));
    await t.pump();

    await t.enterText(kwField(), '   ');
    await t.tap(find.text('Ekle'));
    await t.pump();

    expect(find.text('istanbul'), findsOneWidget);
    expect(find.bySemanticsLabel('istanbul kelimesini kaldır'), findsOneWidget);

    await t.tap(find.bySemanticsLabel('istanbul kelimesini kaldır'));
    await t.pump();
    expect(find.text('istanbul'), findsNothing);
  });

  testWidgets('empty and duplicate names show the error and do not close', (
    t,
  ) async {
    await openSheet(
      t,
      page: categoryFormPage(),
      categories: FakeCategories(duplicates: {'Market'}),
    );

    await t.ensureVisible(find.text('Kaydet'));
    await t.tap(find.text('Kaydet'));
    await t.pumpAndSettle();
    expect(find.text('Kategoriye bir ad ver.'), findsOneWidget);
    expect(repo.calls, isEmpty);

    await t.ensureVisible(nameField());
    await t.enterText(nameField(), 'Market');
    await t.ensureVisible(find.text('Kaydet'));
    await t.tap(find.text('Kaydet'));
    await t.pumpAndSettle();
    expect(find.text('Bu adla bir kategori zaten var.'), findsOneWidget);
    expect(find.text('Kaydet'), findsOneWidget);
    expect(repo.calls, isEmpty);
  });

  testWidgets('Diğer has no name field and no delete', (t) async {
    await openSheet(t, page: categoriesPage());
    await t.tap(find.text('Diğer'));
    await t.pumpAndSettle();

    expect(nameField(), findsNothing);
    // The limit and the new keyword.
    expect(find.byType(TextField), findsNWidgets(2));
    expect(
      find.text('“Diğer” yeniden adlandırılamaz ve silinemez.'),
      findsOneWidget,
    );
    expect(find.text('Kategoriyi sil'), findsNothing);

    await t.ensureVisible(find.text('Kaydet'));
    await t.tap(find.text('Kaydet'));
    await t.pumpAndSettle();
    expect(repo.calls, ['update diger|Diğer|ellipsis|null|']);
    expect(find.text('Diğer kaydedildi'), findsOneWidget);
  });

  testWidgets('delete offers undo', (t) async {
    await openSheet(t, page: categoriesPage());
    await t.tap(find.text('Yemek'));
    await t.pumpAndSettle();

    await t.ensureVisible(find.text('Kategoriyi sil'));
    await t.tap(find.text('Kategoriyi sil'));
    await t.pumpAndSettle();

    expect(repo.calls, ['delete yemek']);
    expect(find.text('Yemek silindi'), findsOneWidget);

    await t.tap(find.text('Geri al'));
    await t.pumpAndSettle();
    expect(repo.calls.last, 'undoDelete yemek');
  });

  testWidgets('edit saves changes and undo restores snapshot', (t) async {
    await openSheet(t, page: categoriesPage());
    await t.tap(find.text('Yemek'));
    await t.pumpAndSettle();

    await t.enterText(nameField(), 'Restoran');
    await t.ensureVisible(find.text('Kaydet'));
    await t.tap(find.text('Kaydet'));
    await t.pumpAndSettle();

    expect(repo.calls, [
      'update yemek|Restoran|utensils|null|kahve,yemek,restoran,döner',
    ]);
    expect(find.text('Restoran kaydedildi'), findsOneWidget);

    await t.tap(find.text('Geri al'));
    await t.pumpAndSettle();
    expect(repo.calls.last, 'restore yemek');
  });

  testWidgets('double tap on Kaydet saves once', (t) async {
    final fake = FakeCategories();
    final gate = Completer<void>();
    fake.delay = () => gate.future;
    await openSheet(t, page: categoryFormPage(), categories: fake);

    await t.enterText(nameField(), 'Kahveci');
    await t.ensureVisible(find.text('Kaydet'));
    await t.tap(find.text('Kaydet'));
    await t.pump();
    await t.tap(find.text('Kaydet'), warnIfMissed: false);
    await t.pump();
    gate.complete();
    await t.pumpAndSettle();

    expect(fake.calls.where((c) => c.startsWith('add')), hasLength(1));
  });

  testWidgets('a category made from another form comes back selected', (
    t,
  ) async {
    final ids = <String>[];
    final root = SheetPage(
      title: 'Gider ekle',
      builder: (context) => MButton(
        label: 'Yeni',
        onPressed: () => SheetController.of(context).push(
          categoryFormPage(kind: 'expense', kindFixed: true, onSaved: ids.add),
        ),
      ),
    );
    await openSheet(t, page: root);
    await t.tap(find.text('Yeni'));
    await t.pumpAndSettle();

    expect(find.text('Yeni gider kategorisi'), findsOneWidget);
    expect(find.bySemanticsLabel('Kategori türü'), findsNothing);

    await t.enterText(nameField(), 'Hobi');
    await t.ensureVisible(find.text('Kaydet'));
    await t.tap(find.text('Kaydet'));
    await t.pumpAndSettle();

    expect(ids, ['new']);
    expect(find.text('Gider ekle'), findsOneWidget);
    expect(find.text('Yeni'), findsOneWidget);
  });

  testWidgets('kindFixed income uses Yeni gelir kategorisi title', (t) async {
    await openSheet(t, page: categoryFormPage(kind: 'income', kindFixed: true));
    expect(find.text('Yeni gelir kategorisi'), findsOneWidget);
    expect(find.bySemanticsLabel('Kategori türü'), findsNothing);
  });

  testWidgets('no overflow at 320×640, text scale 1.6', (t) async {
    final long = 'Uzun kategori adı denemesi '.padRight(40, 'x');
    final fake = FakeCategories(
      categories: [
        catRow(
          'long',
          name: long,
          icon: 'shopping-cart',
          keywords: const [
            'uzunkelimebir',
            'uzunkelimeiki',
            'uzunkelimeuc',
            'dort',
          ],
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
    );
    await openSheet(
      t,
      page: categoriesPage(),
      categories: fake,
      size: const Size(320, 640),
      textScale: 1.6,
    );
    expect(t.takeException(), isNull);

    await t.tap(find.text(long));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  group('monthly limit', () {
    const label = 'Aylık sınır, isteğe bağlı (₺)';
    const hidden = AppPrefs(hideAmounts: true);

    Finder limitInput() => find.descendant(
      of: find.widgetWithText(MTextField, label),
      matching: find.byType(TextField),
    );

    MTextField limitField(WidgetTester t) =>
        t.widget<MTextField>(find.widgetWithText(MTextField, label));

    Future<void> typeLimit(WidgetTester t, String text) async {
      await t.ensureVisible(limitInput());
      await t.enterText(limitInput(), text);
      await t.pump();
    }

    Future<void> save(WidgetTester t) async {
      await t.ensureVisible(find.text('Kaydet'));
      await t.pumpAndSettle();
      await t.tap(find.text('Kaydet'));
      await t.pumpAndSettle();
    }

    final withLimit = catRow(
      'market',
      name: 'Market',
      icon: 'shopping-cart',
      keywords: const ['migros'],
      limit: 800000,
    );

    FakeCategories limited() => FakeCategories(categories: [withLimit]);

    Future<void> openNew(
      WidgetTester t, {
      AppPrefs prefs = const AppPrefs(),
    }) async {
      await openSheet(t, page: categoryFormPage(), prefs: prefs);
      await t.enterText(nameField(), 'Hobi');
    }

    testWidgets('a new expense category saves the typed limit', (t) async {
      await openNew(t);
      expect(limitField(t).hint, 'Sınır yok');
      await typeLimit(t, '1.500');
      await save(t);
      expect(repo.calls, ['add expense|Hobi|ellipsis|null||150000']);
    });

    for (final blank in ['', '  ', '0']) {
      testWidgets('"$blank" saves no limit', (t) async {
        await openNew(t);
        await typeLimit(t, blank);
        await save(t);
        expect(repo.calls, ['add expense|Hobi|ellipsis|null|']);
      });
    }

    testWidgets('bad text and a negative limit are refused', (t) async {
      final haptics = recordHaptics(t);
      await openNew(t);
      await typeLimit(t, 'abc');
      haptics.clear();
      await save(t);
      expect(find.text('Tutarı 1.250,50 gibi yaz.'), findsOneWidget);
      expect(haptics, ['errorNotification']);
      await typeLimit(t, '-5');
      expect(find.text('Tutarı 1.250,50 gibi yaz.'), findsNothing);
      await save(t);
      expect(find.text('Sınır eksi olamaz.'), findsOneWidget);
      expect(repo.calls, isEmpty);
    });

    testWidgets('a saved limit fills the field and survives a rename', (
      t,
    ) async {
      await openSheet(
        t,
        page: categoryFormPage(category: withLimit),
        categories: limited(),
      );
      expect(limitField(t).controller!.text, '8.000');
      await t.enterText(nameField(), 'Bakkal');
      await save(t);
      expect(repo.calls, [
        'update market|Bakkal|shopping-cart|null|migros|800000',
      ]);
    });

    for (final cleared in ['', '0']) {
      testWidgets('changing the field to "$cleared" removes the limit', (
        t,
      ) async {
        await openSheet(
          t,
          page: categoryFormPage(category: withLimit),
          categories: limited(),
        );
        await typeLimit(t, cleared);
        await save(t);
        expect(repo.calls, ['update market|Market|shopping-cart|null|migros']);
      });
    }

    testWidgets('hidden amounts keep the limit when left blank', (t) async {
      await openSheet(
        t,
        page: categoryFormPage(category: withLimit),
        categories: limited(),
        prefs: hidden,
      );
      expect(limitField(t).controller!.text, isEmpty);
      expect(limitField(t).hint, '₺•••');
      await save(t);
      expect(repo.calls, [
        'update market|Market|shopping-cart|null|migros|800000',
      ]);
    });

    for (final (typed, suffix) in [('900', '|90000'), ('0', '')]) {
      testWidgets('hidden amounts still take "$typed"', (t) async {
        await openSheet(
          t,
          page: categoryFormPage(category: withLimit),
          categories: limited(),
          prefs: hidden,
        );
        await typeLimit(t, typed);
        await save(t);
        expect(repo.calls, [
          'update market|Market|shopping-cart|null|migros$suffix',
        ]);
      });
    }

    testWidgets('hidden amounts with no limit still say Sınır yok', (t) async {
      await openNew(t, prefs: hidden);
      expect(limitField(t).hint, 'Sınır yok');
    });

    testWidgets('Diğer takes a limit', (t) async {
      final other = catRow(
        'diger',
        name: 'Diğer',
        icon: 'ellipsis',
        fallback: true,
      );
      await openSheet(t, page: categoryFormPage(category: other));
      await typeLimit(t, '100');
      await save(t);
      expect(repo.calls, ['update diger|Diğer|ellipsis|null||10000']);
    });

    testWidgets('income categories have no limit field', (t) async {
      await openSheet(
        t,
        page: categoryFormPage(kind: 'income', kindFixed: true),
      );
      expect(find.text(label), findsNothing);
      await t.pumpWidget(const SizedBox());
      final salary = catRow('maas', name: 'Maaş', kind: 'income');
      await openSheet(t, page: categoryFormPage(category: salary));
      expect(find.text(label), findsNothing);
      await save(t);
      expect(repo.calls, ['update maas|Maaş|tag|null|']);
    });

    testWidgets('switching to income hides the field and saves none', (
      t,
    ) async {
      await openNew(t);
      await typeLimit(t, 'abc');
      await t.ensureVisible(find.text('Gelir'));
      await t.pumpAndSettle();
      await t.tap(find.text('Gelir'));
      await t.pumpAndSettle();
      expect(find.text(label), findsNothing);
      await save(t);
      expect(repo.calls, ['add income|Hobi|ellipsis|null|']);
    });

    testWidgets('the list names a limit before the keywords', (t) async {
      await openSheet(
        t,
        page: categoriesPage(),
        categories: FakeCategories(
          categories: [
            withLimit,
            catRow('hobi', name: 'Hobi', limit: 10000, order: 1),
            catRow('yemek', name: 'Yemek', keywords: const ['döner'], order: 2),
          ],
        ),
      );
      expect(find.text('₺8.000 sınır · migros'), findsOneWidget);
      expect(find.text('₺100 sınır · Tanıma kelimesi yok'), findsOneWidget);
      expect(find.text('döner'), findsOneWidget);
    });

    testWidgets('the list hides a limit with the other amounts', (t) async {
      await openSheet(
        t,
        page: categoriesPage(),
        categories: limited(),
        prefs: hidden,
      );
      expect(find.text('₺••• sınır · migros'), findsOneWidget);
      expect(find.textContaining('8.000'), findsNothing);
    });

    testWidgets('no overflow at 320×640, text scale 1.6', (t) async {
      await openSheet(
        t,
        page: categoryFormPage(category: withLimit),
        categories: limited(),
        size: const Size(320, 640),
        textScale: 1.6,
      );
      await t.ensureVisible(limitInput());
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  });
  testWidgets('enter saves the category form', (t) async {
    await openSheet(t, page: categoriesPage());
    await t.tap(find.text('Yeni kategori'));
    await t.pumpAndSettle();
    await t.enterText(nameField(), 'Kahveci');
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(repo.calls, hasLength(1));
    expect(repo.calls.single, startsWith('add expense|Kahveci|'));
  });

  testWidgets('enter in the keyword field adds the word only', (t) async {
    await openSheet(t, page: categoriesPage());
    await t.tap(find.text('Yeni kategori'));
    await t.pumpAndSettle();
    await t.enterText(nameField(), 'Kahveci');
    await t.ensureVisible(kwField());
    await t.enterText(kwField(), 'kahve');
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(repo.calls, isEmpty);
    expect(find.text('kahve'), findsOneWidget);
  });
}
