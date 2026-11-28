import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/router.dart';
import 'package:melfi/app/theme.dart';
import 'package:melfi/core/database/app_database.dart';
import 'package:melfi/core/database/database_provider.dart';
import 'package:melfi/features/home/home_providers.dart';
import 'package:melfi/features/money/inbox_screen.dart';
import 'package:melfi/features/money/moves_screen.dart';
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

  Future<Account> accountById(WidgetTester t, String id) async =>
      (await t.runAsync(
        () => (db.select(db.accounts)..where((a) => a.id.equals(id))).getSingle(),
      ))!;

  Future<void> pumpMovesApp(
    WidgetTester t, {
    Size size = const Size(390, 844),
    ThemeData? theme,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    final router = buildRouter(initialLocation: '/money/moves');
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

  group('MovesScreen', () {
    testWidgets('groups by day with totals', (t) async {
      final day1 = DateTime(2026, 11, 27, 14, 0);
      final day2 = DateTime(2026, 11, 25, 11, 0);

      await t.runAsync(() async {
        await db.recordTransaction(
          accountId: 'acc_cash_try',
          type: 'expense',
          amountKurus: 45000,
          occurredAt: day1,
          description: 'MIGROS SANAL',
          categoryId: 'cat_exp_market',
        );
        await db.recordTransaction(
          accountId: 'acc_isbank_checking',
          type: 'income',
          amountKurus: 100000,
          occurredAt: day1.add(const Duration(hours: 1)),
          description: 'Freelance',
          categoryId: 'cat_inc_freelance',
        );
        await db.recordTransaction(
          accountId: 'acc_cash_try',
          type: 'expense',
          amountKurus: 20000,
          occurredAt: day2,
          description: 'Kahve',
          categoryId: 'cat_exp_dining',
        );
      });

      await pumpMovesApp(t);

      expect(find.byType(MovesScreen), findsOneWidget);
      final header1 = DateFormat('d MMMM EEEE', 'tr_TR').format(day1);
      final header2 = DateFormat('d MMMM EEEE', 'tr_TR').format(day2);
      expect(find.text(header1), findsOneWidget);
      expect(find.text(header2), findsOneWidget);

      // Day 1 total: +100000 - 45000 = +55000 (+₺550,00).
      expect(find.text('+₺550,00'), findsOneWidget);
      // Day 2 total: -20000 (-₺200,00) appears in header and row.
      expect(find.text('-₺200,00'), findsWidgets);

      await unmountAndFlushDrift(t);
    });

    testWidgets('search filters', (t) async {
      await t.runAsync(() async {
        await db.recordTransaction(
          accountId: 'acc_cash_try',
          type: 'expense',
          amountKurus: 45000,
          occurredAt: DateTime(2026, 11, 27, 10, 0),
          description: 'MİGROS SANAL',
          categoryId: 'cat_exp_market',
        );
        await db.recordTransaction(
          accountId: 'acc_cash_try',
          type: 'expense',
          amountKurus: 12000,
          occurredAt: DateTime(2026, 11, 27, 12, 0),
          description: 'Kahve Dünyası',
          categoryId: 'cat_exp_dining',
        );
      });

      await pumpMovesApp(t);
      expect(find.text('MİGROS SANAL'), findsOneWidget);
      expect(find.text('Kahve Dünyası'), findsOneWidget);

      await t.enterText(find.byKey(const Key('moveSearch')), 'mig');
      await t.pump();

      expect(find.text('MİGROS SANAL'), findsOneWidget);
      expect(find.text('Kahve Dünyası'), findsNothing);

      await unmountAndFlushDrift(t);
    });

    testWidgets('swipe deletes and undo restores', (t) async {
      final balanceBefore = (await accountById(t, 'acc_cash_try')).balanceKurus;

      await t.runAsync(
        () => db.recordTransaction(
          accountId: 'acc_cash_try',
          type: 'expense',
          amountKurus: 45000,
          occurredAt: DateTime(2026, 11, 27, 10, 0),
          description: 'MIGROS SANAL',
          categoryId: 'cat_exp_market',
        ),
      );

      final balanceAfterSave =
          (await accountById(t, 'acc_cash_try')).balanceKurus;
      expect(balanceAfterSave, balanceBefore - 45000);

      await pumpMovesApp(t);
      expect(find.text('MIGROS SANAL'), findsOneWidget);

      await t.fling(find.text('MIGROS SANAL'), const Offset(-400, 0), 1000);
      await t.pumpAndSettle();
      await settle(t);

      expect(find.text('Silindi'), findsOneWidget);
      expect(find.text('Geri al'), findsOneWidget);
      expect(find.text('MIGROS SANAL'), findsNothing);
      expect(
        (await accountById(t, 'acc_cash_try')).balanceKurus,
        balanceBefore,
      );

      await t.tap(find.text('Geri al'));
      await settle(t);
      await t.pumpAndSettle();

      expect(find.text('MIGROS SANAL'), findsOneWidget);
      expect(
        (await accountById(t, 'acc_cash_try')).balanceKurus,
        balanceAfterSave,
      );

      await unmountAndFlushDrift(t);
    });

    testWidgets('tap opens edit and keeps description when category changes', (
      t,
    ) async {
      await t.runAsync(
        () => db.recordTransaction(
          accountId: 'acc_cash_try',
          type: 'expense',
          amountKurus: 45000,
          occurredAt: DateTime(2026, 11, 27, 10, 0),
          description: 'MIGROS SANAL',
          categoryId: 'cat_exp_other',
        ),
      );

      await pumpMovesApp(t);
      await t.tap(find.text('MIGROS SANAL'));
      await settle(t);
      await t.pumpAndSettle();

      expect(find.text('Düzenle'), findsOneWidget);

      // Change category to Market & Gıda and save.
      final marketChip = find.descendant(
        of: find.byKey(const Key('categoryChips')),
        matching: find.text('Market & Gıda'),
      );
      await t.ensureVisible(marketChip);
      await t.pump();
      await t.tap(marketChip);
      await t.pump();

      final saveBtn = find.byKey(const Key('saveExpense'));
      await t.ensureVisible(saveBtn);
      await t.pump();
      await t.tap(saveBtn);
      await settle(t);
      await t.pumpAndSettle();

      final txs = (await t.runAsync(() => db.watchRecentTransactions().first))!;
      expect(txs, hasLength(1));
      expect(txs.single.description, 'MIGROS SANAL');
      expect(txs.single.categoryId, 'cat_exp_market');

      await unmountAndFlushDrift(t);
    });

    testWidgets('banner shows count and navigates to inbox', (t) async {
      await t.runAsync(() async {
        await db.recordTransaction(
          accountId: 'acc_cash_try',
          type: 'expense',
          amountKurus: 30000,
          occurredAt: DateTime(2026, 11, 27, 10, 0),
          description: 'MIGROS SANAL',
          categoryId: 'cat_exp_other',
          needsReview: true,
        );
        await db.recordTransaction(
          accountId: 'acc_cash_try',
          type: 'expense',
          amountKurus: 15000,
          occurredAt: DateTime(2026, 11, 27, 11, 0),
          description: 'MIGROS JET',
          categoryId: 'cat_exp_other',
          needsReview: true,
        );
      });

      await pumpMovesApp(t);

      final banner = find.byKey(const Key('inboxBanner'));
      expect(banner, findsOneWidget);
      expect(
        find.descendant(
          of: banner,
          matching: find.text('İncelenecekler · 2'),
        ),
        findsOneWidget,
      );

      await t.tap(banner);
      await settle(t);
      await t.pumpAndSettle();
      expect(find.byType(InboxScreen), findsOneWidget);

      await unmountAndFlushDrift(t);
    });

    testWidgets('account and category filter chips filter the list', (t) async {
      await t.runAsync(() async {
        await db.recordTransaction(
          accountId: 'acc_cash_try',
          type: 'expense',
          amountKurus: 45000,
          occurredAt: DateTime(2026, 11, 27, 10, 0),
          description: 'MIGROS SANAL',
          categoryId: 'cat_exp_market',
        );
        await db.recordTransaction(
          accountId: 'acc_isbank_checking',
          type: 'expense',
          amountKurus: 12000,
          occurredAt: DateTime(2026, 11, 27, 12, 0),
          description: 'Kahve',
          categoryId: 'cat_exp_dining',
        );
      });

      await pumpMovesApp(t);
      expect(find.text('MIGROS SANAL'), findsOneWidget);
      expect(find.text('Kahve'), findsOneWidget);

      await t.tap(find.text('Tüm kartlar'));
      await t.pumpAndSettle();
      await t.tap(find.text('Nakit Cüzdan').last);
      await t.pumpAndSettle();

      expect(find.text('MIGROS SANAL'), findsOneWidget);
      expect(find.text('Kahve'), findsNothing);

      // Reset account filter and test category filter.
      await t.tap(find.text('Nakit Cüzdan').first);
      await t.pumpAndSettle();
      await t.tap(find.text('Tüm kartlar').last);
      await t.pumpAndSettle();
      expect(find.text('Kahve'), findsOneWidget);

      await t.tap(find.text('Tüm kategoriler'));
      await t.pumpAndSettle();
      final diningOption = find.text('Yeme İçme & Kafe').last;
      await t.ensureVisible(diningOption);
      await t.pump();
      await t.tap(diningOption);
      await t.pumpAndSettle();

      expect(find.text('MIGROS SANAL'), findsNothing);
      expect(find.text('Kahve'), findsOneWidget);

      await unmountAndFlushDrift(t);
    });

    testWidgets('empty state and no overflow at 360 in light and dark', (
      t,
    ) async {
      for (final theme in [buildLightTheme(), buildDarkTheme()]) {
        await pumpMovesApp(t, size: const Size(360, 844), theme: theme);
        expect(find.text('Bu ay hareket yok.'), findsOneWidget);
        expect(t.takeException(), isNull);
        await unmountAndFlushDrift(t);
      }
    });
  });
}
