import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/theme.dart';
import 'package:melfi/core/database/app_database.dart';
import 'package:melfi/core/database/database_provider.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/debt/card_detail_screen.dart';
import 'package:melfi/features/debt/card_form.dart';
import 'package:melfi/features/home/home_providers.dart';
import 'package:melfi/features/money/moves_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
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

  /// Real Drift I/O does not run inside testWidgets' fake-async zone, so let
  /// it progress on the real clock, then rebuild with the results.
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

  Future<String> createUserCard({String? last4 = '4821'}) {
    return db.createCreditCard(
      name: 'İş Bankası',
      bankName: 'İş Bankası',
      creditLimitKurus: 31210000,
      currentDebtKurus: 4252528,
      closingDay: 10,
      dueDay: 20,
      minPaymentRate: 0.40,
      contractualMonthlyRate: 0.045,
      overdueMonthlyRate: 0.048,
      last4: last4,
    );
  }

  Future<Account> accountById(WidgetTester t, String id) async {
    return (await t.runAsync(
      () => (db.select(db.accounts)..where((a) => a.id.equals(id))).getSingle(),
    ))!;
  }

  Future<void> pumpDetail(
    WidgetTester t, {
    required String cardId,
    required DateTime today,
    ThemeData? theme,
    Size size = const Size(390, 844),
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          todayProvider.overrideWithValue(today),
        ],
        child: MaterialApp(
          theme: theme ?? buildLightTheme(),
          home: CardDetailScreen(accountId: cardId),
        ),
      ),
    );
    await settle(t);
    await t.pump(const Duration(milliseconds: 500));
  }

  group('CardDetailScreen', () {
    testWidgets('detail shows user numbers', (t) async {
      final cardId = (await t.runAsync(() => createUserCard()))!;
      await pumpDetail(t, cardId: cardId, today: DateTime(2026, 11, 27));

      expect(find.byType(CardFace), findsOneWidget);
      expect(t.getSize(find.byType(CardFace)).width, lessThanOrEqualTo(380));
      expect(find.text('•••• 4821'), findsOneWidget);

      expect(find.text('Kesim'), findsOneWidget);
      expect(find.text('Son ödeme'), findsOneWidget);
      expect(find.text('Limit'), findsOneWidget);
      expect(find.byType(BerrakBar), findsOneWidget);

      expect(find.text('Asgari ödeme'), findsOneWidget);
      expect(find.text('tahmini'), findsOneWidget);
      expect(find.text('₺17.010,11'), findsOneWidget);

      expect(find.text('En iyi alım günü'), findsOneWidget);
      expect(find.text('11'), findsOneWidget);

      expect(find.text('Asgari ödeme tuzağı'), findsOneWidget);
      final trapFinder = find.textContaining('14 ay');
      expect(trapFinder, findsOneWidget);
      expect(find.textContaining('₺6.804,42'), findsOneWidget);
      expect(
        t.widget<Text>(trapFinder).style?.color,
        BerrakColors.light.debt,
      );

      expect(find.text('Düzenle'), findsOneWidget);

      await unmountAndFlushDrift(t);
    });

    testWidgets('period spending lists only this period', (t) async {
      final today = DateTime(2026, 11, 27);
      final cardId = (await t.runAsync(() => createUserCard()))!;

      // Closing day 10 -> current period is 2026-11-11 .. 2026-12-10.
      await t.runAsync(
        () => db.recordTransaction(
          accountId: cardId,
          type: 'expense',
          amountKurus: 50000,
          occurredAt: DateTime(2026, 11, 5),
          description: 'Eski Market',
          categoryId: 'cat_exp_market',
        ),
      );
      await t.runAsync(
        () => db.recordTransaction(
          accountId: cardId,
          type: 'expense',
          amountKurus: 120000,
          occurredAt: DateTime(2026, 11, 12),
          description: 'Migros',
          categoryId: 'cat_exp_market',
        ),
      );
      await t.runAsync(
        () => db.recordTransaction(
          accountId: cardId,
          type: 'expense',
          amountKurus: 35000,
          occurredAt: DateTime(2026, 11, 20),
          description: 'Kahve Dünyası',
          categoryId: 'cat_exp_dining',
        ),
      );

      await pumpDetail(t, cardId: cardId, today: today);

      final sectionFinder = find.text('Bu dönemin harcamaları');
      await t.ensureVisible(sectionFinder);
      await t.pump();

      expect(sectionFinder, findsOneWidget);
      expect(find.byType(MoveRow), findsNWidgets(2));
      expect(find.text('Migros'), findsOneWidget);
      expect(find.text('Kahve Dünyası'), findsOneWidget);
      expect(find.text('Eski Market'), findsNothing);
      expect(find.text('₺1.550,00'), findsOneWidget);

      await unmountAndFlushDrift(t);
    });

    testWidgets('Ödeme yaptım records and undo restores', (t) async {
      final today = DateTime(2026, 11, 12);
      await t.runAsync(
        () => db.adjustAccountBalance('acc_isbank_checking', 2000000),
      );
      final cardId = (await t.runAsync(() => createUserCard()))!;

      await pumpDetail(t, cardId: cardId, today: today);

      final payButton = find.text('Ödeme yaptım');
      await t.ensureVisible(payButton);
      await t.pump();
      await t.tap(payButton);
      await t.pumpAndSettle();
      await settle(t);

      // Payment sheet defaults to minimum and shows quick chips.
      expect(find.text('Asgari'), findsOneWidget);
      expect(find.text('Tamamı'), findsOneWidget);
      final amountField = t.widget<TextField>(
        find.byKey(const Key('payAmountField')),
      );
      expect(amountField.controller?.text, '17010,11');

      // Select checking account explicitly and save.
      final checkingChip = find.text('İş Bankası Vadesiz');
      await t.ensureVisible(checkingChip);
      await t.pump();
      await t.tap(checkingChip);
      await t.pump();

      final saveBtn = find.byKey(const Key('saveCardPayment'));
      await t.ensureVisible(saveBtn);
      await t.pump();
      await t.tap(saveBtn);
      await settle(t);
      await t.pump(const Duration(milliseconds: 500));

      expect((await accountById(t, 'acc_isbank_checking')).balanceKurus, 298989);
      expect((await accountById(t, cardId)).balanceKurus, -2551517);

      expect(find.text('Ödeme kaydedildi'), findsOneWidget);
      expect(find.text('Geri al'), findsOneWidget);

      await t.tap(find.text('Geri al'));
      await settle(t);
      await t.pump(const Duration(milliseconds: 500));

      expect(
        (await accountById(t, 'acc_isbank_checking')).balanceKurus,
        2000000,
      );
      expect((await accountById(t, cardId)).balanceKurus, -4252528);

      await unmountAndFlushDrift(t);
    });

    testWidgets('Düzenle opens edit card form and saves changes', (t) async {
      final cardId = (await t.runAsync(() => createUserCard()))!;
      await pumpDetail(t, cardId: cardId, today: DateTime(2026, 11, 27));

      await t.tap(find.text('Düzenle'));
      await settle(t);
      await t.pumpAndSettle();

      expect(find.byType(CardForm), findsOneWidget);
      await t.enterText(find.byKey(const Key('cardNameField')), 'Maximum Gold');
      await t.pump();

      final saveBtn = find.byKey(const Key('saveCard'));
      await t.ensureVisible(saveBtn);
      await t.pump();
      await t.tap(saveBtn);
      await settle(t);
      await t.pumpAndSettle();

      expect((await accountById(t, cardId)).name, 'Maximum Gold');

      await unmountAndFlushDrift(t);
    });

    testWidgets('no overflow at 360 in light and dark', (t) async {
      final cardId = (await t.runAsync(() => createUserCard()))!;
      await t.runAsync(
        () => db.recordTransaction(
          accountId: cardId,
          type: 'expense',
          amountKurus: 125050,
          occurredAt: DateTime(2026, 11, 15),
          description: 'Uzun İşyeri Adı Market Alışverişi',
          categoryId: 'cat_exp_market',
        ),
      );

      for (final theme in [buildLightTheme(), buildDarkTheme()]) {
        await pumpDetail(
          t,
          cardId: cardId,
          today: DateTime(2026, 11, 27),
          theme: theme,
          size: const Size(360, 844),
        );
        expect(t.takeException(), isNull);

        final payButton = find.text('Ödeme yaptım');
        await t.ensureVisible(payButton);
        await t.pump();
        await t.tap(payButton);
        await t.pumpAndSettle();
        await settle(t);

        expect(t.takeException(), isNull);
        await unmountAndFlushDrift(t);
      }
    });
  });
}
