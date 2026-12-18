import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/features/savings/savings_model.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/savings/savings_screen.dart';
import 'package:melfi/features/savings/savings_tiles.dart';
import 'package:melfi/features/tab_reselect.dart';

import '../../support/host.dart';
import '../../support/ledger.dart';
import '../../support/savings.dart';
import '../../support/wallet.dart';

/// Lets a test change the data the screen shows.
class _Data extends Notifier<SavingsData> {
  _Data(this.initial);

  final SavingsData initial;

  @override
  SavingsData build() => initial;

  void set(SavingsData value) => state = value;
}

late NotifierProvider<_Data, SavingsData> _dataProvider;

void main() {
  final wallet = testWallet(
    accounts: [
      cashAcc(balance: 125000),
      acc('a', name: 'Garanti Vadesiz', balance: 4230000),
      acc('b', name: 'Enpara Birikim', balance: 2000000),
    ],
  );

  Future<ProviderContainer> pump(
    WidgetTester t, {
    SavingsData? data,
    Size size = const Size(390, 844),
    bool reduceMotion = false,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final start = data ?? sampleSavings();
    _dataProvider = NotifierProvider<_Data, SavingsData>(() => _Data(start));
    await t.pumpWidget(
      host(
        WideLayout(allowed: true, child: const SavingsScreen()),
        reduceMotion: reduceMotion,
        overrides: [
          ...ledgerOverrides(
            wallet: wallet,
            savingsOverride: savingsProvider.overrideWith(
              (ref) => AsyncData(ref.watch(_dataProvider)),
            ),
          ),
        ],
      ),
    );
    await t.pumpAndSettle();
    return ProviderScope.containerOf(t.element(find.byType(SavingsScreen)));
  }

  Future<void> showWishes(WidgetTester t) async {
    await t.tap(find.text('İstek listesi').first);
    await t.pumpAndSettle();
  }

  testWidgets('phone shows total 33.900 and counts', (t) async {
    await pump(t);
    expect(find.text('Toplam ayrılan'), findsOneWidget);
    expect(find.text('₺33.900'), findsOneWidget);
    expect(find.text('3 hedef · 4 istek'), findsOneWidget);
    expect(find.text('Tatil'), findsOneWidget);
    expect(find.text('₺12.000 / ₺30.000'), findsOneWidget);
    expect(find.text('₺18.000 kaldı'), findsOneWidget);
    expect(find.text('%40'), findsOneWidget);
  });

  testWidgets('goal tile shows Geri al only when money is held', (t) async {
    final data = buildSavings(
      goals: [testGoal('dolu', 'Dolu', 100000), testGoal('bos', 'Boş', 100000)],
      items: const [],
      setAsides: [testRow('a', 50000, goal: 'dolu')],
      liveAccountIds: {'a'},
    );
    await pump(t, data: data);
    expect(find.text('Ayır'), findsNWidgets(2));
    expect(find.text('Geri al'), findsOneWidget);
  });

  testWidgets('filter İhtiyaç hides wants', (t) async {
    await pump(t);
    await showWishes(t);
    expect(find.text('Kulaklık'), findsOneWidget);
    await t.tap(find.text('İhtiyaç').first);
    await t.pumpAndSettle();
    expect(find.text('Kulaklık'), findsNothing);
    expect(find.text('Kitaplık'), findsNothing);
    expect(find.text('Çamaşır makinesi'), findsOneWidget);
  });

  testWidgets('complete item shows Satın al instead of its price', (t) async {
    await pump(t);
    await showWishes(t);
    expect(find.text('Satın al'), findsOneWidget);
    expect(find.textContaining('Tamamlandı'), findsOneWidget);
    expect(find.text('₺3.400'), findsNothing);
    expect(find.text('₺4.250'), findsOneWidget);
    expect(find.text('₺6.000 / ₺18.999'), findsOneWidget);
  });

  testWidgets('bought and dropped sections open and show the dropped total', (
    t,
  ) async {
    // Tall enough that both sections fit without scrolling.
    await pump(t, size: const Size(390, 1400));
    await showWishes(t);
    expect(find.text('Kahve makinesi'), findsNothing);
    await t.tap(find.text('Alındı (2)'));
    await t.pumpAndSettle();
    expect(find.text('Kahve makinesi'), findsOneWidget);
    expect(find.text('₺7.500'), findsOneWidget);
    await t.tap(find.text('Vazgeçtiklerim (1)'));
    await t.pumpAndSettle();
    expect(find.text('Akıllı saat'), findsOneWidget);
    expect(
      find.text('Vazgeçtiğin ürünlerin toplamı. Bu para harcanmadı.'),
      findsOneWidget,
    );
  });

  testWidgets('empty states show their one sentence and button', (t) async {
    await pump(t, data: emptySavings);
    expect(find.text('Henüz hedef yok.'), findsOneWidget);
    expect(find.text('Hedef ekle'), findsWidgets);
    await showWishes(t);
    expect(find.text('İstek listen boş.'), findsOneWidget);
    expect(find.text('İstek ekle'), findsWidgets);
  });

  testWidgets('web shows both columns side by side at 1440 wide', (t) async {
    await pump(t, size: const Size(1440, 960));
    final goals = find.text('Hedefler');
    // The third top tile is also labelled İstek listesi; the column comes last.
    final wishes = find.text('İstek listesi').last;
    expect(goals, findsOneWidget);
    expect(find.text('İstek listesi'), findsNWidgets(2));
    expect(t.getTopLeft(wishes).dx, greaterThan(t.getTopLeft(goals).dx + 300));
    Finder tileOf(Finder f) =>
        find.ancestor(of: f, matching: find.byType(Tile)).first;
    expect(t.getTopLeft(tileOf(wishes)).dy, t.getTopLeft(tileOf(goals)).dy);
    expect(find.text('Çamaşır makinesi'), findsOneWidget);
    expect(find.text('Tatil'), findsOneWidget);
    expect(find.text('Hedeflerde'), findsOneWidget);
  });

  testWidgets('a narrow web window stacks the columns', (t) async {
    await pump(t, size: const Size(760, 900));
    expect(t.takeException(), isNull);
    // Stacked: the Hedefler/İstek listesi selector is back.
    expect(find.byType(MSegmented<WishFilter>), findsNothing);
    expect(find.text('Tatil'), findsOneWidget);
    expect(find.text('Hedefler'), findsOneWidget);
  });

  testWidgets('reduce motion: leaving row has no size animation', (t) async {
    final container = await pump(t, reduceMotion: true);
    await showWishes(t);
    expect(find.text('Kitaplık'), findsOneWidget);
    final data = sampleSavings();
    container
        .read(_dataProvider.notifier)
        .set(
          SavingsData(
            goals: data.goals,
            items: data.items.where((i) => i.item.id != 'kitaplik').toList(),
            bought: data.bought,
            dropped: data.dropped,
            totalKurus: data.totalKurus,
            droppedKurus: data.droppedKurus,
            reservedByAccount: data.reservedByAccount,
            setAsides: data.setAsides,
          ),
        );
    await t.pump();
    await t.pump();
    expect(find.text('Kitaplık'), findsNothing);
  });

  testWidgets('a leaving row closes over time', (t) async {
    final container = await pump(t);
    await showWishes(t);
    final data = sampleSavings();
    container
        .read(_dataProvider.notifier)
        .set(
          SavingsData(
            goals: data.goals,
            items: data.items.where((i) => i.item.id != 'kitaplik').toList(),
            bought: data.bought,
            dropped: data.dropped,
            totalKurus: data.totalKurus,
            droppedKurus: data.droppedKurus,
            reservedByAccount: data.reservedByAccount,
            setAsides: data.setAsides,
          ),
        );
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Kitaplık'), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.text('Kitaplık'), findsNothing);
  });

  testWidgets('tapping Birikim again goes back to Hedefler and Tümü', (
    t,
  ) async {
    final container = await pump(t);
    await showWishes(t);
    await t.tap(find.text('İhtiyaç').first);
    await t.pumpAndSettle();
    expect(find.text('Kulaklık'), findsNothing);
    container.read(tabReselectProvider.notifier).tap(tabSavings);
    await t.pumpAndSettle();
    expect(find.text('Tatil'), findsOneWidget);
    await showWishes(t);
    expect(find.text('Kulaklık'), findsOneWidget);
  });

  testWidgets('every phone tile takes part in the intro, in order', (t) async {
    Future<List<int>> orders() async => [
      for (final e in t.widgetList<Enter>(find.byType(Enter))) e.order,
    ];
    await pump(t);
    // Total, selector, three goals.
    expect(await orders(), [0, 1, 2, 3, 4]);
    await showWishes(t);
    // Total, selector, filter, list, sections.
    expect(await orders(), [0, 1, 2, 3, 4]);
  });
}
