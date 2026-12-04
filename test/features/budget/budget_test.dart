import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/budget/budget_model.dart';
import 'package:melfi/domain/budget.dart';
import 'package:melfi/domain/year_month.dart';
import 'package:melfi/features/budget/budget_screen.dart';
import 'package:melfi/features/budget/limit_sheet.dart';
import 'package:melfi/features/ledger/entry_parts.dart';
import 'package:melfi/features/ledger/ledger_model.dart';
import 'package:melfi/features/wallet/wallet_ui.dart';

import '../../support/haptics.dart';
import '../../support/ledger.dart';
import '../../support/sheet.dart';

/// Market ₺8.000, Yemek ₺300; Ulaşım and Diğer have none.
List<Category> limited({
  int? market = 800000,
  int? yemek = 30000,
  int? ulasim,
}) => [
  catRow(
    'market',
    name: 'Market',
    icon: 'shopping-cart',
    order: 0,
    limit: market,
  ),
  catRow('yemek', name: 'Yemek', icon: 'utensils', order: 1, limit: yemek),
  catRow('ulasim', name: 'Ulaşım', icon: 'car', order: 2, limit: ulasim),
  catRow('diger', name: 'Diğer', icon: 'ellipsis', fallback: true, order: 3),
  catRow('maas', name: 'Maaş', kind: 'income', icon: 'briefcase'),
];

/// November: Market ₺1.000, Yemek ₺450, Ulaşım ₺200. October: Market ₺500.
List<Movement> spending() => [
  mv(
    'm1',
    amount: 100000,
    date: DateTime(2026, 11, 3),
    category: 'market',
    card: 'max',
  ),
  mv(
    'y1',
    amount: 45000,
    date: DateTime(2026, 11, 20),
    category: 'yemek',
    card: 'max',
  ),
  mv(
    'u1',
    amount: 20000,
    date: DateTime(2026, 11, 10),
    category: 'ulasim',
    card: 'max',
  ),
  mv(
    'oct',
    amount: 50000,
    date: DateTime(2026, 10, 5),
    category: 'market',
    card: 'max',
  ),
];

final november = YearMonth(2026, 11);

void main() {
  late FakeCategories categories;

  List<dynamic> overrides({
    List<Movement>? moves,
    List<Category>? cats,
    AppPrefs prefs = const AppPrefs(),
    DateTime? now,
  }) {
    categories = FakeCategories(categories: cats ?? limited());
    return ledgerOverrides(
      prefs: prefs,
      now: now,
      moves: FakeMoves(moves: moves ?? spending()),
      categories: categories,
    );
  }

  Future<ProviderContainer> pumpBudget(
    WidgetTester t, {
    List<Movement>? moves,
    List<Category>? cats,
    AppPrefs prefs = const AppPrefs(),
    DateTime? now,
    Size size = const Size(390, 844),
    double textScale = 1,
    bool broken = false,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...overrides(moves: moves, cats: cats, prefs: prefs, now: now).cast(),
          if (broken)
            budgetProvider.overrideWith(
              (ref, month) => AsyncError<Budget>('kırık', StackTrace.empty),
            ),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: ToastHost(child: app!),
          ),
          home: const Scaffold(body: BudgetScreen()),
        ),
      ),
    );
    await t.pumpAndSettle();
    return ProviderScope.containerOf(t.element(find.byType(BudgetScreen)));
  }

  Future<void> openLimit(
    WidgetTester t,
    SheetPage page, {
    List<Category>? cats,
    List<Movement>? moves,
    AppPrefs prefs = const AppPrefs(),
    Size size = const Size(390, 844),
    double textScale = 1,
  }) => pumpSheet(
    t,
    page,
    overrides: overrides(moves: moves, cats: cats, prefs: prefs),
    size: size,
    textScale: textScale,
  );

  Color? colorOf(WidgetTester t, String text) =>
      t.widget<Text>(find.text(text)).style?.color;

  ShareBar bar(WidgetTester t, String key) =>
      t.widget<ShareBar>(find.byKey(Key(key)));

  String figures(WidgetTester t, String id) => [
    for (final part in ['budgetSpent', 'budgetLimit'])
      t.widget<Text>(find.byKey(Key('$part-$id'))).data,
  ].join(' ');

  MeterRing ring(WidgetTester t, String id) =>
      t.widget<MeterRing>(find.byKey(Key('budgetRing-$id')));

  MeterBar total(WidgetTester t) =>
      t.widget<MeterBar>(find.byKey(const Key('budgetTotalBar')));

  final unbudgeted = find.byKey(const Key('unbudgetedTray'));
  Finder inUnbudgeted(Finder f) => find.descendant(of: unbudgeted, matching: f);

  bool enabled(WidgetTester t, String label) =>
      t.widget<MButton>(find.widgetWithText(MButton, label)).onPressed != null;

  bool stepEnabled(WidgetTester t, String label) =>
      t
          .widget<Pressable>(
            find.byWidgetPredicate(
              (w) => w is Pressable && w.semanticLabel == label,
            ),
          )
          .onTap !=
      null;

  Finder step(String label) =>
      find.byWidgetPredicate((w) => w is Pressable && w.semanticLabel == label);

  String amount(WidgetTester t) =>
      t.widget<AmountDisplay>(find.byType(AmountDisplay)).text;

  Future<void> keys(WidgetTester t, String typed) async {
    for (final d in typed.split('')) {
      await tapOn(
        t,
        find.descendant(of: find.byType(Keypad), matching: find.text(d)),
      );
    }
  }

  List<String> textsWithDigits(WidgetTester t) => [
    for (final w in t.widgetList<Text>(find.byType(Text)))
      if (RegExp(r'\d').hasMatch(w.data ?? w.textSpan?.toPlainText() ?? ''))
        w.data ?? w.textSpan!.toPlainText(),
  ];

  group('Bütçe tab', () {
    testWidgets('the panel and rows show the month against the limits', (
      t,
    ) async {
      await pumpBudget(t);
      expect(find.text('Bütçe'), findsOneWidget);
      expect(find.text('Kasım 2026'), findsOneWidget);
      expect(find.text('Harcanan'), findsOneWidget);
      // Ulaşım has no limit, so its spending is in no figure.
      expect(find.text('₺1.450'), findsOneWidget);
      expect(find.text('/ ₺8.300'), findsOneWidget);
      expect(
        find.text('Taksitler ve tekrarlayanlar dahildir.'),
        findsOneWidget,
      );
      expect(find.text('Market'), findsOneWidget);
      expect(figures(t, 'market'), '₺1.000 / ₺8.000');
      expect(find.text('₺7.000 kaldı'), findsOneWidget);
      expect(find.text('Yemek'), findsOneWidget);
      expect(figures(t, 'yemek'), '₺450 / ₺300');
      expect(find.text('₺150 aşıldı'), findsOneWidget);
      // Ulaşım and Diğer have no limit: only in Bütçesiz.
      expect(find.text('Ulaşım'), findsOneWidget);
      expect(inUnbudgeted(find.text('Ulaşım')), findsOneWidget);
      expect(inUnbudgeted(find.text('Diğer')), findsOneWidget);
      // In reading order: Market, then Yemek beside it.
      expect(
        t.getTopLeft(find.text('Market')).dx,
        lessThan(t.getTopLeft(find.text('Yemek')).dx),
      );
      expect(ring(t, 'market').share, closeTo(0.125, 1e-9));
      expect(ring(t, 'yemek').share, 1);
      expect(total(t).share, closeTo(145000 / 830000, 1e-9));
    });

    testWidgets('rows take the colour of their state', (t) async {
      // Ulaşım is at 95 %: near with the default 90.
      await pumpBudget(t, cats: limited(ulasim: 21000));
      const c = MelfiColors.light;
      expect(colorOf(t, '₺7.000 kaldı'), c.text);
      expect(colorOf(t, '₺10 kaldı'), c.warn);
      expect(colorOf(t, '₺150 aşıldı'), c.danger);
      expect(ring(t, 'market').color, c.text);
      expect(ring(t, 'ulasim').color, c.warn);
      expect(ring(t, 'yemek').color, c.dangerBar);
      expect(total(t).color, c.accent);
    });

    testWidgets('the warning threshold comes from the settings', (t) async {
      await pumpBudget(
        t,
        cats: limited(ulasim: 23000), // 87 %
        prefs: const AppPrefs(budgetWarn: 80),
      );
      expect(colorOf(t, '₺30 kaldı'), MelfiColors.light.warn);
      await t.pumpWidget(const SizedBox());
      await pumpBudget(t, cats: limited(ulasim: 23000));
      expect(colorOf(t, '₺30 kaldı'), MelfiColors.light.text);
    });

    testWidgets('the total bar turns red once the total is over', (t) async {
      await pumpBudget(t, cats: limited(market: 50000, yemek: 30000));
      expect(find.text('/ ₺800'), findsOneWidget);
      expect(total(t).color, MelfiColors.light.dangerBar);
      expect(total(t).share, 1);
    });

    testWidgets('only what Hareketler counts is spent', (t) async {
      await pumpBudget(
        t,
        now: DateTime(2026, 11, 20, 10),
        moves: [
          mv(
            'a',
            amount: 1000,
            date: DateTime(2026, 11, 20),
            category: 'market',
          ),
          mv(
            'later',
            amount: 2000,
            date: DateTime(2026, 11, 25),
            category: 'market',
          ),
          mv(
            'part',
            amount: 4000,
            date: DateTime(2026, 11, 25),
            category: 'market',
            card: 'max',
            purchase: 'tv',
            installmentNo: 2,
          ),
          mv(
            'next-part',
            amount: 8000,
            date: DateTime(2026, 12, 25),
            category: 'market',
            card: 'max',
            purchase: 'tv',
            installmentNo: 3,
          ),
          mv(
            'waiting',
            amount: 16000,
            date: DateTime(2026, 11, 1),
            category: 'market',
            status: 'pending',
          ),
          mv(
            'skipped',
            amount: 32000,
            date: DateTime(2026, 11, 1),
            category: 'market',
            status: 'skipped',
          ),
          mv(
            'gone',
            amount: 64000,
            date: DateTime(2026, 11, 1),
            category: 'market',
            deletedAt: DateTime(2026, 11, 2),
          ),
        ],
      );
      expect(figures(t, 'market'), '₺50 / ₺8.000');
    });

    testWidgets('the arrows move the shared month, with today\'s limits', (
      t,
    ) async {
      final container = await pumpBudget(t);
      await tapOn(t, step('Önceki ay'));
      expect(find.text('Ekim 2026'), findsOneWidget);
      expect(container.read(viewedMonthProvider), YearMonth(2026, 10));
      expect(figures(t, 'market'), '₺500 / ₺8.000');
      expect(figures(t, 'yemek'), '₺0 / ₺300');
      // October is the first month with a record.
      expect(stepEnabled(t, 'Önceki ay'), isFalse);
      await tapOn(t, step('Sonraki ay'));
      expect(find.text('Kasım 2026'), findsOneWidget);
      expect(stepEnabled(t, 'Sonraki ay'), isFalse);
    });

    testWidgets('the month button opens the picker', (t) async {
      await pumpBudget(t);
      await tapOn(t, find.text('Kasım 2026'));
      expect(find.text('Bu aya dön'), findsOneWidget);
    });

    testWidgets('Bütçesiz lists categories without a limit', (t) async {
      await pumpBudget(t);
      expect(t.widget<Tile>(unbudgeted).kind, TileKind.tray);
      expect(inUnbudgeted(find.text('Ulaşım')), findsOneWidget);
      expect(inUnbudgeted(find.text('₺200')), findsOneWidget);
      expect(inUnbudgeted(find.text('Bütçe koy')), findsNWidgets(2));
      expect(find.text('Sınır ekle'), findsNothing);
    });

    testWidgets("Bütçe koy opens that category's limit", (t) async {
      await pumpBudget(t);
      await tapOn(
        t,
        find.descendant(
          of: find.byKey(const Key('setLimit-ulasim')),
          matching: find.text('Bütçe koy'),
        ),
      );
      expect(find.text('Kasım 2026: ₺200 harcandı'), findsOneWidget);
      expect(find.text('aylık sınır'), findsOneWidget);
    });

    testWidgets('no Bütçesiz once every expense category has a limit', (
      t,
    ) async {
      await pumpBudget(
        t,
        cats: [
          catRow('market', name: 'Market', limit: 100),
          catRow('diger', name: 'Diğer', fallback: true, limit: 100),
          catRow('maas', name: 'Maaş', kind: 'income'),
        ],
      );
      expect(unbudgeted, findsNothing);
    });

    testWidgets('no limits: a sentence and Bütçe koy in the tray', (t) async {
      await pumpBudget(t, cats: limited(market: null, yemek: null));
      expect(find.byKey(const Key('budgetTotal')), findsNothing);
      expect(find.text('Harcanan'), findsNothing);
      expect(
        inUnbudgeted(
          find.text('Harcamalara sınır koy, ilerlemesi burada görünsün.'),
        ),
        findsOneWidget,
      );
      // Market, Yemek, Ulaşım and Diğer.
      expect(inUnbudgeted(find.text('Bütçe koy')), findsNWidgets(4));
      expect(find.text('Kasım 2026'), findsOneWidget);
    });

    testWidgets('no limits: Bütçesiz enters first', (t) async {
      await pumpBudget(t, cats: limited(market: null, yemek: null));
      expect(
        t
            .widget<Enter>(
              find.descendant(of: unbudgeted, matching: find.byType(Enter)),
            )
            .order,
        0,
      );
    });

    testWidgets('a budget that cannot open says so in a tray', (t) async {
      await pumpBudget(t, broken: true);
      final message = find.text('Bütçe açılamadı.');
      expect(message, findsOneWidget);
      expect(
        t
            .widget<Tile>(
              find.ancestor(of: message, matching: find.byType(Tile)),
            )
            .kind,
        TileKind.tray,
      );
    });

    testWidgets('each category is a tray tile with a ring', (t) async {
      await pumpBudget(t, cats: limited(ulasim: 21000));
      final tiles = find.byType(BudgetCategoryTile);
      expect(tiles, findsNWidgets(3));
      for (final e in tiles.evaluate()) {
        final tile = find.descendant(
          of: find.byWidget(e.widget),
          matching: find.byType(Tile),
        );
        expect(t.widget<Tile>(tile).kind, TileKind.tray);
        expect(
          find.descendant(
            of: find.byWidget(e.widget),
            matching: find.byType(MeterRing),
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('categories come in pairs', (t) async {
      await pumpBudget(t, cats: limited(ulasim: 21000));
      final tiles = find.byType(BudgetCategoryTile);
      final a = t.getRect(tiles.at(0));
      final b = t.getRect(tiles.at(1));
      final c = t.getRect(tiles.at(2));
      expect(b.top, a.top);
      expect(b.left, greaterThan(a.right));
      expect(c.top, greaterThan(a.bottom));
      expect(c.width, greaterThan(a.width * 1.8));
    });

    testWidgets('the total tile is white with a bar', (t) async {
      await pumpBudget(t);
      expect(
        t.widget<Tile>(find.byKey(const Key('budgetTotal'))).kind,
        TileKind.plain,
      );
      expect(find.byKey(const Key('budgetTotalBar')), findsOneWidget);
    });

    testWidgets('a month change does not replay the intro', (t) async {
      await pumpBudget(t);
      await t.tap(step('Önceki ay'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 16));
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Opacity &&
              w.opacity < 1 &&
              w.child is Transform &&
              (w.child! as Transform).child is Transform,
        ),
        findsNothing,
      );
      await t.pumpAndSettle();
    });

    testWidgets('a row opens its limit sheet for the viewed month', (t) async {
      await pumpBudget(t);
      await tapOn(t, step('Önceki ay'));
      await tapOn(t, find.text('Market'));
      expect(find.text('Ekim 2026: ₺500 harcandı'), findsOneWidget);
      expect(find.text('aylık sınır'), findsOneWidget);
    });

    testWidgets('saving a limit updates the tab; undo takes it back', (
      t,
    ) async {
      await pumpBudget(t);
      await tapOn(t, find.text('Market'));
      await tapOn(t, step('500 artır'));
      await tapOn(t, find.text('Kaydet'));
      expect(figures(t, 'market'), '₺1.000 / ₺8.500');
      await tapOn(t, find.text('Geri al'));
      expect(figures(t, 'market'), '₺1.000 / ₺8.000');
    });

    testWidgets('hidden amounts show no digit', (t) async {
      await pumpBudget(t, prefs: const AppPrefs(hideAmounts: true));
      expect(textsWithDigits(t), ['Kasım 2026']);
    });

    testWidgets('figures in half tiles stay readable', (t) async {
      for (final (size, scale) in [
        (const Size(375, 812), 1.0),
        (const Size(320, 640), 1.6),
      ]) {
        await pumpBudget(
          t,
          size: size,
          textScale: scale,
          cats: limited(market: 123456700, yemek: 200000000),
        );
        // Drawn height, after any shrinking: the spent figure keeps at
        // least the size of body text.
        final spent = find.byKey(const Key('budgetSpent-market'));
        expect(
          t.getRect(spent).height,
          greaterThanOrEqualTo(15),
          reason: '$size × $scale',
        );
      }
    });

    testWidgets('tile figures stay inside their tile', (t) async {
      await pumpBudget(t, size: const Size(600, 900));
      // Each tile's figures end inside its padding.
      for (final id in ['market', 'yemek']) {
        final tile = find.ancestor(
          of: find.byKey(Key('budgetRing-$id')),
          matching: find.byType(BudgetCategoryTile),
        );
        for (final part in ['budgetRing', 'budgetSpent', 'budgetLimit']) {
          expect(
            t.getTopRight(find.byKey(Key('$part-$id'))).dx,
            lessThanOrEqualTo(t.getTopRight(tile).dx - 14 + 0.5),
            reason: '$part-$id',
          );
        }
      }
    });

    testWidgets('no overflow on a small screen with large text', (t) async {
      await pumpBudget(
        t,
        size: const Size(320, 640),
        textScale: 1.6,
        cats: [
          catRow(
            'market',
            name: 'Çok uzun bir kategori adı burada',
            limit: 999999999,
          ),
          // A second limit makes a pair of half tiles.
          catRow('yemek', name: 'Yine çok uzun bir kategori adı', limit: 100),
          catRow('diger', name: 'Diğer', fallback: true),
        ],
        moves: [
          mv(
            'big',
            amount: 987654321,
            date: DateTime(2026, 11, 3),
            category: 'market',
          ),
        ],
      );
      expect(find.byType(TilePair), findsOneWidget);
      await t.drag(find.byType(ListView), const Offset(0, -600));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  });

  group('limit sheet', () {
    testWidgets('shows the month, the limit and what is left', (t) async {
      await openLimit(t, limitPage('market', november));
      expect(find.text('Market'), findsOneWidget);
      expect(find.text('Kasım 2026: ₺1.000 harcandı'), findsOneWidget);
      expect(amount(t), '₺8.000');
      expect(find.text('aylık sınır'), findsOneWidget);
      expect(find.text('₺7.000 kaldı'), findsOneWidget);
      expect(bar(t, 'limitBar').share, closeTo(0.125, 1e-9));
      expect(enabled(t, 'Kaydet'), isTrue);
      expect(find.text('Sınırı kaldır'), findsOneWidget);
    });

    testWidgets('the 500 buttons step the limit and the note', (t) async {
      await openLimit(t, limitPage('market', november));
      await tapOn(t, step('500 artır'));
      expect(amount(t), '₺8.500');
      expect(find.text('₺7.500 kaldı'), findsOneWidget);
      await tapOn(t, step('500 azalt'));
      await tapOn(t, step('500 azalt'));
      expect(amount(t), '₺7.500');
      expect(categories.calls, isEmpty);
    });

    testWidgets('500 azalt stops at ₺500', (t) async {
      await openLimit(
        t,
        limitPage('market', november),
        cats: limited(market: 60000),
      );
      await tapOn(t, step('500 azalt'));
      expect(amount(t), '₺100');
      expect(stepEnabled(t, '500 azalt'), isFalse);
      await t.pumpWidget(const SizedBox());
      await openLimit(
        t,
        limitPage('market', november),
        cats: limited(market: 50000),
      );
      expect(stepEnabled(t, '500 azalt'), isFalse);
    });

    testWidgets('typing replaces the limit and the note follows', (t) async {
      await openLimit(t, limitPage('market', november));
      await keys(t, '900');
      expect(amount(t), '₺900');
      expect(find.text('₺100 aşıldı'), findsOneWidget);
      expect(colorOf(t, '₺100 aşıldı'), MelfiColors.light.danger);
      expect(bar(t, 'limitBar').color, MelfiColors.light.dangerBar);
      await tapOn(t, step('500 artır'));
      expect(amount(t), '₺1.400');
    });

    testWidgets('backspace edits the starting limit', (t) async {
      await openLimit(t, limitPage('market', november));
      await tapOn(t, find.byIcon(Lu.delete));
      expect(amount(t), '₺800');
    });

    testWidgets('Kaydet saves once with undo', (t) async {
      final haptics = recordHaptics(t);
      await openLimit(t, limitPage('market', november));
      await keys(t, '9000');
      haptics.clear();
      await tapOn(t, find.text('Kaydet'));
      expect(categories.calls, ['setLimit market 900000']);
      expect(find.text('Market sınırı kaydedildi'), findsOneWidget);
      expect(haptics, ['successNotification']);
      expect(find.text('aylık sınır'), findsNothing);
      await tapOn(t, find.text('Geri al'));
      expect(categories.calls.last, 'restore market');
    });

    testWidgets('Sınırı kaldır removes it with a warning and undo', (t) async {
      final haptics = recordHaptics(t);
      await openLimit(t, limitPage('market', november));
      haptics.clear();
      await tapOn(t, find.text('Sınırı kaldır'));
      expect(categories.calls, ['setLimit market null']);
      expect(find.text('Market sınırı kaldırıldı'), findsOneWidget);
      expect(haptics, ['warningNotification']);
      expect(find.text('aylık sınır'), findsNothing);
      await tapOn(t, find.text('Geri al'));
      expect(categories.calls.last, 'restore market');
    });

    for (final button in ['Kaydet', 'Sınırı kaldır']) {
      testWidgets('a double tap on $button changes once', (t) async {
        await openLimit(t, limitPage('market', november));
        final gate = Completer<void>();
        categories.delay = () => gate.future;
        await t.ensureVisible(find.text(button));
        await t.tap(find.text(button));
        await t.pump();
        await t.tap(find.text(button), warnIfMissed: false);
        await t.tap(
          find.text(button == 'Kaydet' ? 'Sınırı kaldır' : 'Kaydet'),
          warnIfMissed: false,
        );
        await t.pump();
        gate.complete();
        await t.pumpAndSettle();
        expect(categories.calls, hasLength(1));
        expect(find.byType(Keypad), findsNothing);
        expect(find.text('Aç'), findsOneWidget);
      });
    }

    testWidgets('figures hold still while the sheet saves and leaves', (
      t,
    ) async {
      await openLimit(t, limitPage('ulasim', november));
      await keys(t, '900');
      await t.ensureVisible(find.text('Kaydet'));
      await t.tap(find.text('Kaydet'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(amount(t), '₺900');
      expect(find.text('Sınırı kaldır'), findsNothing);
      await t.pumpAndSettle();
    });

    testWidgets('a failed save keeps the sheet and says so', (t) async {
      await openLimit(t, limitPage('market', november));
      categories.delay = () => Future.error(StateError('disk'));
      await tapOn(t, find.text('Kaydet'));
      expect(find.text('Kaydedilemedi.'), findsOneWidget);
      expect(find.text('aylık sınır'), findsOneWidget);
      expect(enabled(t, 'Kaydet'), isTrue);
    });

    testWidgets('a new limit starts empty and cannot save zero', (t) async {
      await openLimit(t, limitPage('ulasim', november));
      expect(amount(t), '₺0');
      expect(enabled(t, 'Kaydet'), isFalse);
      expect(find.text('Sınırı kaldır'), findsNothing);
      expect(stepEnabled(t, '500 azalt'), isFalse);
      await keys(t, '0');
      expect(enabled(t, 'Kaydet'), isFalse);
      await tapOn(t, step('500 artır'));
      expect(amount(t), '₺500');
      expect(enabled(t, 'Kaydet'), isTrue);
    });

    testWidgets('hardware keys type the limit', (t) async {
      await openLimit(t, limitPage('market', november));
      await t.sendKeyEvent(LogicalKeyboardKey.digit7);
      await t.sendKeyEvent(LogicalKeyboardKey.digit5);
      await t.pumpAndSettle();
      expect(amount(t), '₺75');
    });

    testWidgets('hidden amounts show no digit until a key', (t) async {
      await openLimit(
        t,
        limitPage('market', november),
        prefs: const AppPrefs(hideAmounts: true),
      );
      expect(amount(t), '₺***');
      // Only the month and the keys themselves carry digits.
      List<String> figures() =>
          textsWithDigits(t)
              .where((s) => s.length > 1 && !s.startsWith('Kasım 2026'))
              .toList();
      expect(figures(), isEmpty);
      await tapOn(t, step('500 artır'));
      expect(amount(t), '₺***');
      expect(figures(), isEmpty);
      await keys(t, '7');
      expect(amount(t), '₺7');
    });

    testWidgets('no overflow on a small screen with large text', (t) async {
      await openLimit(
        t,
        limitPage('market', november),
        cats: limited(market: 999999900),
        size: const Size(320, 640),
        textScale: 1.6,
      );
      await t.ensureVisible(find.text('Sınırı kaldır'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  });

  group('undo with the sheet open again', () {
    Future<void> saveAndReopen(WidgetTester t, String row) async {
      await tapOn(t, find.text(row));
      await keys(t, '9000');
      await tapOn(t, find.text('Kaydet'));
      await tapOn(t, find.text(row));
      expect(amount(t), '₺9.000');
    }

    testWidgets('the sheet follows the undone limit', (t) async {
      await pumpBudget(t);
      await saveAndReopen(t, 'Market');
      await tapOn(t, find.text('Geri al'));
      expect(amount(t), '₺8.000');
      expect(find.text('₺7.000 kaldı'), findsNWidgets(2));
    });

    testWidgets('undoing a first limit empties the sheet', (t) async {
      await pumpBudget(t, cats: limited(yemek: null));
      await tapOn(
        t,
        find.descendant(
          of: find.byKey(const Key('setLimit-yemek')),
          matching: find.text('Bütçe koy'),
        ),
      );
      await keys(t, '9000');
      await tapOn(t, find.text('Kaydet'));
      await tapOn(t, find.text('Yemek'));
      expect(find.text('Sınırı kaldır'), findsOneWidget);
      await tapOn(t, find.text('Geri al'));
      expect(amount(t), '₺0');
      expect(find.text('Sınırı kaldır'), findsNothing);
      expect(enabled(t, 'Kaydet'), isFalse);
    });

    testWidgets('a figure being typed is left alone', (t) async {
      await pumpBudget(t);
      await saveAndReopen(t, 'Market');
      await keys(t, '7');
      await tapOn(t, find.text('Geri al'));
      expect(amount(t), '₺7');
    });

    testWidgets('a stepped figure is left alone', (t) async {
      await pumpBudget(t);
      await saveAndReopen(t, 'Market');
      await tapOn(t, step('500 artır'));
      await tapOn(t, find.text('Geri al'));
      expect(amount(t), '₺9.500');
    });
  });

  group('over by less than a lira, with kuruş off', () {
    const noKurus = AppPrefs(showKurus: false);

    for (final (limit, note) in [
      (99960, '₺0,40 aşıldı'),
      (99999, '₺0,01 aşıldı'),
      (99950, '₺1 aşıldı'),
    ]) {
      testWidgets('reads $note, never over by nothing', (t) async {
        await pumpBudget(
          t,
          cats: limited(market: limit),
          prefs: noKurus,
        );
        expect(find.text(note), findsOneWidget);
        expect(find.text('₺0 aşıldı'), findsNothing);
      });
    }

    testWidgets('hidden amounts stay hidden', (t) async {
      await pumpBudget(
        t,
        cats: limited(market: 99960),
        prefs: const AppPrefs(showKurus: false, hideAmounts: true),
      );
      expect(textsWithDigits(t), ['Kasım 2026']);
    });
  });

  group('new limit sheet', () {
    testWidgets('lists the expense categories without a limit', (t) async {
      await openLimit(t, newLimitPage(november));
      expect(find.text('Sınır ekle'), findsOneWidget);
      expect(find.text('Ulaşım'), findsOneWidget);
      expect(find.text('₺200 harcandı'), findsOneWidget);
      expect(find.text('Diğer'), findsOneWidget);
      expect(find.text('₺0 harcandı'), findsOneWidget);
      expect(find.text('Market'), findsNothing);
      expect(find.text('Maaş'), findsNothing);
    });

    testWidgets('a row pushes its limit sheet and saving closes', (t) async {
      await openLimit(t, newLimitPage(november));
      await tapOn(t, find.text('Ulaşım'));
      expect(find.text('Kasım 2026: ₺200 harcandı'), findsOneWidget);
      await keys(t, '1000');
      await tapOn(t, find.text('Kaydet'));
      expect(categories.calls, ['setLimit ulasim 100000']);
      expect(find.text('Ulaşım sınırı kaydedildi'), findsOneWidget);
      expect(find.text('Sınır ekle'), findsNothing);
      expect(find.byType(Keypad), findsNothing);
    });

    testWidgets('no overflow on a small screen with large text', (t) async {
      await openLimit(
        t,
        newLimitPage(november),
        size: const Size(320, 640),
        textScale: 1.6,
      );
      expect(t.takeException(), isNull);
    });
  });
  testWidgets('enter saves the limit sheet', (t) async {
    await openLimit(t, limitPage('market', november));
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(find.text('Sınırı kaldır'), findsNothing);
  });
}
