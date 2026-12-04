import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/app.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/app/router.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/budget/budget_screen.dart';
import 'package:melfi/features/settings/budget_page.dart';

import '../../support/db.dart';
import '../../support/haptics.dart';
import '../../support/ledger.dart';
import '../../support/sheet.dart';
import '../../support/wallet.dart';

void main() {
  late AppDatabase db;

  Future<ProviderContainer> open(
    WidgetTester t,
    SheetPage page, {
    AppPrefs prefs = const AppPrefs(),
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    db = testDb();
    addTearDown(db.close);
    await t.runAsync(db.readSettings);
    await pumpSheet(
      t,
      page,
      overrides: [
        databaseProvider.overrideWithValue(db),
        ...ledgerOverrides(prefs: prefs),
      ],
      size: size,
      textScale: textScale,
    );
    return ProviderScope.containerOf(t.element(find.byType(Scaffold).first));
  }

  MSegmented<int> segmented(WidgetTester t) =>
      t.widget<MSegmented<int>>(find.byType(MSegmented<int>));

  testWidgets('the page shows the saved share', (t) async {
    await open(t, budgetPage(), prefs: const AppPrefs(budgetWarn: 80));
    expect(find.text('Bütçe'), findsOneWidget);
    expect(find.text('Ne zaman uyarsın'), findsOneWidget);
    expect(find.text('%80'), findsOneWidget);
    expect(find.text('%90'), findsOneWidget);
    expect(find.text('%100'), findsOneWidget);
    expect(find.text('Kategori sınırlarını düzenle'), findsOneWidget);
    expect(segmented(t).value, 80);
  });

  testWidgets('picking a share saves it with a selection tick', (t) async {
    final haptics = recordHaptics(t);
    final container = await open(t, budgetPage());
    haptics.clear();
    await tapOn(t, find.text('%100'));
    expect(container.read(prefsProvider).budgetWarn, 100);
    expect(segmented(t).value, 100);
    expect(haptics, ['selectionClick']);
    final stored = await t.runAsync(db.readSettings);
    expect(stored!['budget_warn_percent'], '100');
  });

  testWidgets('settings opens the page', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    db = testDb();
    await t.runAsync(db.readSettings);
    final router = buildRouter();
    addTearDown(router.dispose);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          ...ledgerOverrides(wallet: testWallet()),
        ],
        child: MelfiApp(router: router),
      ),
    );
    await t.pumpAndSettle();
    await tapOn(t, find.bySemanticsLabel('Ayarlar'));
    await tapOn(t, find.text('Bütçe').last);
    expect(find.text('Ne zaman uyarsın'), findsOneWidget);

    await tapOn(t, find.text('Kategori sınırlarını düzenle'));
    expect(find.text('Ne zaman uyarsın'), findsNothing);
    expect(find.text('Ayarlar'), findsNothing);
    expect(find.byType(BudgetScreen), findsOneWidget);
    expect(
      find.text('Harcamalara sınır koy, ilerlemesi burada görünsün.'),
      findsOneWidget,
    );
  });

  testWidgets('no overflow on a small screen with large text', (t) async {
    await open(t, budgetPage(), size: const Size(320, 640), textScale: 1.6);
    expect(t.takeException(), isNull);
  });
}
