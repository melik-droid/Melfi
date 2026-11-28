import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/router.dart';
import 'package:melfi/app/theme.dart';
import 'package:melfi/core/database/app_database.dart';
import 'package:melfi/core/database/database_provider.dart';
import 'package:melfi/features/home/home_providers.dart';
import 'package:melfi/features/money/inbox_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final fixedToday = DateTime(2026, 11, 27);

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('tr_TR');
  });

  late AppDatabase db;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 3; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump();
    }
  }

  Future<void> unmountAndFlushDrift(WidgetTester t) async {
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(milliseconds: 1));
  }

  Future<void> pumpInboxApp(
    WidgetTester t, {
    Size size = const Size(390, 844),
    ThemeData? theme,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    final router = buildRouter(initialLocation: '/money/inbox');
    addTearDown(router.dispose);

    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          todayProvider.overrideWithValue(fixedToday),
        ],
        child: MaterialApp.router(
          theme: theme ?? buildLightTheme(),
          routerConfig: router,
        ),
      ),
    );
    await settle(t);
    await t.pumpAndSettle();
  }

  group('InboxScreen', () {
    testWidgets('inbox confirm with rule', (t) async {
      await t.runAsync(() async {
        await db.recordTransaction(
          accountId: 'acc_cash_try',
          type: 'expense',
          amountKurus: 45000,
          occurredAt: DateTime(2026, 11, 27, 14, 0),
          description: 'MIGROS SANAL',
          categoryId: 'cat_exp_other',
          needsReview: true,
        );
        await db.recordTransaction(
          accountId: 'acc_cash_try',
          type: 'expense',
          amountKurus: 18500,
          occurredAt: DateTime(2026, 11, 27, 10, 0),
          description: 'MIGROS JET',
          categoryId: 'cat_exp_other',
          needsReview: true,
        );
      });

      await pumpInboxApp(t);

      expect(find.byType(InboxScreen), findsOneWidget);
      expect(find.text('MIGROS SANAL'), findsOneWidget);
      expect(find.text('MIGROS JET'), findsOneWidget);
      expect(find.byKey(const Key('ruleToggle')), findsNothing);

      // Choose Market & Gıda on the first item (MIGROS SANAL).
      await t.tap(find.text('Market & Gıda').first);
      await t.pump();

      final toggle = find.byKey(const Key('ruleToggle'));
      expect(toggle, findsOneWidget);
      expect(
        find.text('Hep böyle olsun · MIGROS → Market & Gıda'),
        findsOneWidget,
      );

      // Turn on the rule toggle and tap Onayla on the first item.
      await t.tap(toggle);
      await t.pump();

      await t.tap(find.text('Onayla').first);
      await settle(t);
      await t.pumpAndSettle();

      expect(find.text('Kural eklendi'), findsOneWidget);
      expect(find.text('MIGROS SANAL'), findsNothing);
      expect(find.text('MIGROS JET'), findsOneWidget);

      // The second item (MIGROS JET) now shows Market & Gıda selected.
      final selectedChip = find.byWidgetPredicate(
        (w) =>
            w is Semantics &&
            w.properties.label == 'Market & Gıda' &&
            w.properties.selected == true,
      );
      expect(selectedChip, findsOneWidget);

      // Merchant rule was saved with pattern MIGROS.
      final rules = (await t.runAsync(() => db.watchMerchantRules().first))!;
      expect(rules, hasLength(1));
      expect(rules.single.pattern, 'MIGROS');
      expect(rules.single.categoryId, 'cat_exp_market');

      // Confirming the second item without touching its chips saves Market & Gıda.
      await t.tap(find.text('Onayla').first);
      await settle(t);
      await t.pumpAndSettle();

      expect(find.text('İncelenecek hareket yok.'), findsOneWidget);
      final allTxs = (await t.runAsync(
        () => db.watchRecentTransactions().first,
      ))!;
      final jetTx = allTxs.singleWhere((tx) => tx.description == 'MIGROS JET');
      expect(jetTx.categoryId, 'cat_exp_market');
      expect(jetTx.needsReview, isFalse);

      await unmountAndFlushDrift(t);
    });

    testWidgets('empty state and no overflow at 360 in light and dark', (
      t,
    ) async {
      for (final theme in [buildLightTheme(), buildDarkTheme()]) {
        await pumpInboxApp(t, size: const Size(360, 844), theme: theme);
        expect(find.text('İncelenecek hareket yok.'), findsOneWidget);
        expect(t.takeException(), isNull);
        await unmountAndFlushDrift(t);
      }
    });
  });
}
