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
import 'package:melfi/core/financial_engine/debt_strategy_engine.dart';
import 'package:melfi/features/debt/card_detail_screen.dart';
import 'package:melfi/features/debt/card_form.dart';
import 'package:melfi/features/debt/debt_providers.dart';
import 'package:melfi/features/debt/debt_screen.dart';
import 'package:melfi/features/home/home_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final fixedToday = DateTime(2026, 11, 28);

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

  Future<String> seedUserCase() async {
    await db.createRecurringRule(
      title: 'Maaş',
      type: 'income',
      accountId: 'acc_isbank_checking',
      amountKurus: 1200000,
      dayOfMonth: 15,
    );
    await db.createRecurringRule(
      title: 'Claude',
      type: 'expense',
      kind: 'subscription',
      accountId: 'acc_isbank_checking',
      amountKurus: 100000,
      dayOfMonth: 5,
    );
    await db.createRecurringRule(
      title: 'HBO Max',
      type: 'expense',
      kind: 'subscription',
      accountId: 'acc_isbank_checking',
      amountKurus: 11500,
      dayOfMonth: 28,
    );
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
      last4: '4821',
    );
  }

  Future<void> pumpDebtApp(
    WidgetTester t, {
    Size size = const Size(390, 844),
    ThemeData? theme,
    String initialLocation = '/debt',
    double? policyRate,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    final router = buildRouter(initialLocation: initialLocation);
    addTearDown(router.dispose);

    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          todayProvider.overrideWithValue(fixedToday),
          if (policyRate != null)
            policyRateProvider.overrideWithValue(policyRate),
        ],
        child: MaterialApp.router(
          theme: theme ?? buildLightTheme(),
          routerConfig: router,
        ),
      ),
    );
    await settle(t);
    await t.pump(const Duration(milliseconds: 800));
  }

  group('DebtScreen', () {
    testWidgets('no debt hides the payoff chart', (t) async {
      await pumpDebtApp(t);
      expect(find.text('Borçsuz'), findsOneWidget);
      expect(find.byKey(const Key('payoffChart')), findsNothing);
      await unmountAndFlushDrift(t);
    });

    testWidgets('user case summary', (t) async {
      await t.runAsync(seedUserCase);
      await pumpDebtApp(t);

      expect(find.byType(DebtScreen), findsOneWidget);
      expect(find.text('Toplam borç'), findsOneWidget);
      expect(find.text('₺42.525,28'), findsWidgets);
      expect(find.text('Borçsuz Şubat 2027'), findsOneWidget);
      expect(find.byKey(const Key('payoffChart')), findsOneWidget);
      expect(find.textContaining('Politika faizi'), findsNothing);

      await unmountAndFlushDrift(t);
    });

    testWidgets('shows policy rate chip when policyRateProvider is non-null', (
      t,
    ) async {
      await t.runAsync(seedUserCase);
      await pumpDebtApp(t, policyRate: 45.0);

      expect(find.text('Politika faizi %45'), findsOneWidget);

      await unmountAndFlushDrift(t);
    });

    testWidgets('slider writes setting and Özet free drops', (t) async {
      await t.runAsync(seedUserCase);
      await pumpDebtApp(t);

      final sliderFinder = find.byKey(const Key('debtExtraSlider'));
      await t.ensureVisible(sliderFinder);
      await t.pump();

      // Income is ₺12.000 -> max extra = ₺6.000 (600000 kuruş), 24 divisions of ₺250.
      // ₺2.000 is 1/3 of the track.
      final slider = t.widget<Slider>(sliderFinder);
      expect(slider.max, 600000);
      slider.onChanged?.call(200000);
      slider.onChangeEnd?.call(200000);
      await settle(t);
      await t.pump(const Duration(milliseconds: 500));

      final storedExtra = await t.runAsync(
        () => db.watchSetting(kDebtExtraKurusKey).first,
      );
      expect(storedExtra, '200000');

      // Navigate to Özet and verify free amount dropped by ₺2.000 to -₺8.125,11.
      await t.tap(
        find.descendant(
          of: find.byKey(const Key('bottomBar')),
          matching: find.text('Özet'),
        ),
      );
      await settle(t);
      await t.pump(const Duration(milliseconds: 600));

      expect(find.text('-₺8.125,11'), findsOneWidget);

      await unmountAndFlushDrift(t);
    });

    testWidgets('strategy toggle stores snowball', (t) async {
      await t.runAsync(seedUserCase);
      await pumpDebtApp(t);

      final snowballFinder = find.text('Kartopu');
      await t.ensureVisible(snowballFinder);
      await t.pump();
      await t.tap(snowballFinder);
      await settle(t);

      final stored = await t.runAsync(
        () => db.watchSetting(kDebtStrategyKey).first,
      );
      expect(stored, DebtPayoffStrategy.snowball.name);

      await unmountAndFlushDrift(t);
    });

    testWidgets('tapping front card navigates to /debt/card/<id>', (t) async {
      final cardId = (await t.runAsync(seedUserCase))!;
      await pumpDebtApp(t);

      await t.tap(find.byKey(const Key('walletFront')));
      await settle(t);
      await t.pump(const Duration(milliseconds: 500));

      expect(find.byType(CardDetailScreen), findsOneWidget);
      expect(
        t.widget<CardDetailScreen>(find.byType(CardDetailScreen)).accountId,
        cardId,
      );

      await unmountAndFlushDrift(t);
    });

    testWidgets('add debt asks type first and Kredi shows loan form', (
      t,
    ) async {
      await t.runAsync(seedUserCase);
      await pumpDebtApp(t);

      final addDebtFinder = find.text('Borç ekle');
      await t.ensureVisible(addDebtFinder);
      await t.pump();
      await t.tap(addDebtFinder);
      await t.pumpAndSettle();

      expect(find.text('Kart'), findsWidgets);
      expect(find.text('Kredi'), findsOneWidget);
      expect(find.text('KMH'), findsOneWidget);
      expect(find.text('Kişisel borç'), findsOneWidget);

      await t.tap(find.text('Kredi'));
      await t.pumpAndSettle();

      expect(find.byKey(const Key('loanNameField')), findsOneWidget);
      expect(find.byKey(const Key('loanPrincipalField')), findsOneWidget);
      expect(find.byKey(const Key('loanRateField')), findsOneWidget);
      expect(find.byKey(const Key('loanTermField')), findsOneWidget);

      await t.enterText(
        find.byKey(const Key('loanNameField')),
        'İhtiyaç Kredisi',
      );
      await t.enterText(find.byKey(const Key('loanBankField')), 'İş Bankası');
      await t.enterText(find.byKey(const Key('loanPrincipalField')), '50000');
      await t.pump();

      final saveBtn = find.byKey(const Key('saveLoanButton'));
      await t.ensureVisible(saveBtn);
      await t.pump();
      await t.tap(saveBtn);
      await settle(t);
      await t.pumpAndSettle();

      final loans = (await t.runAsync(() => db.watchActiveLoans().first))!;
      expect(loans, hasLength(1));
      expect(loans.single.name, 'İhtiyaç Kredisi');
      expect(loans.single.principalKurus, 5000000);

      await unmountAndFlushDrift(t);
    });

    testWidgets('wide shows detail on the right at 1440', (t) async {
      await t.runAsync(seedUserCase);
      await pumpDebtApp(t, size: const Size(1440, 900));

      expect(find.byType(DebtScreen), findsOneWidget);
      expect(find.byType(CardDetailBody), findsOneWidget);
      expect(find.text('Asgari ödeme tuzağı'), findsOneWidget);
      expect(find.textContaining('14 ay'), findsOneWidget);

      await unmountAndFlushDrift(t);
    });

    testWidgets('wide tapping back card switches detail without navigating', (
      t,
    ) async {
      await t.runAsync(seedUserCase);
      await t.runAsync(
        () => db.createCreditCard(
          name: 'Bonus',
          bankName: 'Garanti',
          creditLimitKurus: 10000000,
          currentDebtKurus: 1500000,
          closingDay: 15,
          dueDay: 25,
          minPaymentRate: 0.40,
          contractualMonthlyRate: 0.045,
          overdueMonthlyRate: 0.048,
          last4: '9999',
        ),
      );
      await pumpDebtApp(t, size: const Size(1440, 900));

      // First card (İş Bankası) is shown in right column initially.
      expect(
        find.descendant(
          of: find.byType(CardDetailBody),
          matching: find.text('•••• 4821'),
        ),
        findsOneWidget,
      );

      // Tap back card (Garanti) in WalletStack -> updates detail without pushing.
      await t.tap(find.text('Garanti'));
      await settle(t);
      await t.pumpAndSettle();

      expect(find.byType(DebtScreen), findsOneWidget);
      expect(find.byType(CardDetailScreen), findsNothing);
      expect(
        find.descendant(
          of: find.byType(CardDetailBody),
          matching: find.text('•••• 9999'),
        ),
        findsOneWidget,
      );

      await unmountAndFlushDrift(t);
    });

    testWidgets('shows avalanche interest savings comparison when above 0', (
      t,
    ) async {
      // Smaller balance at lower rate + larger balance at higher rate so
      // avalanche beats snowball with extra budget.
      await t.runAsync(
        () => db.createCreditCard(
          name: 'Yüksek Faiz Kart',
          bankName: 'Banka A',
          creditLimitKurus: 10000000,
          currentDebtKurus: 4000000,
          closingDay: 10,
          dueDay: 20,
          minPaymentRate: 0.20,
          contractualMonthlyRate: 0.05,
          overdueMonthlyRate: 0.055,
        ),
      );
      await t.runAsync(
        () => db.createPersonalDebt(
          personName: 'Sıfır Faiz Borç',
          direction: 'i_owe',
          totalAmountKurus: 1000000,
        ),
      );
      await t.runAsync(() => db.putSetting(kDebtExtraKurusKey, '200000'));
      await pumpDebtApp(t);

      expect(find.textContaining('Çığ, Kartopu\'ya göre'), findsOneWidget);
      expect(find.textContaining('daha az faiz'), findsOneWidget);

      await unmountAndFlushDrift(t);
    });

    testWidgets('add debt supports Kart, KMH, and Kişisel borç', (t) async {
      await pumpDebtApp(t);

      Future<void> openAddDebt() async {
        final btn = find.byKey(const Key('addDebtButton'));
        await t.drag(find.byType(SingleChildScrollView).first, const Offset(0, -300));
        await t.pumpAndSettle();
        await t.ensureVisible(btn);
        await t.pump();
        await t.tap(btn);
        await t.pumpAndSettle();
      }

      // 1. Kart opens CardForm.
      await openAddDebt();
      await t.tap(find.text('Kart'));
      await t.pumpAndSettle();
      expect(find.byType(CardForm), findsOneWidget);
      Navigator.of(t.element(find.byType(CardForm))).pop();
      await t.pumpAndSettle();

      // 2. KMH saves to DB.
      await openAddDebt();
      await t.tap(find.text('KMH'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('kmhNameField')), 'Ek Hesap');
      await t.enterText(find.byKey(const Key('kmhLimitField')), '30000');
      await t.enterText(find.byKey(const Key('kmhUsedField')), '5000');
      await t.pump();
      final saveKmh = find.byKey(const Key('saveKmhButton'));
      await t.ensureVisible(saveKmh);
      await t.pump();
      await t.tap(saveKmh);
      await settle(t);
      await t.pumpAndSettle();

      final kmhs = (await t.runAsync(() => db.watchKmhAccounts().first))!;
      expect(kmhs, hasLength(1));
      expect(kmhs.single.$1.balanceKurus, -500000);

      // 3. Kişisel borç saves to DB.
      await openAddDebt();
      await t.tap(find.text('Kişisel borç'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('personalNameField')), 'Mehmet');
      await t.enterText(find.byKey(const Key('personalAmountField')), '2500');
      await t.pump();
      final savePersonal = find.byKey(const Key('savePersonalDebtButton'));
      await t.ensureVisible(savePersonal);
      await t.pump();
      await t.tap(savePersonal);
      await settle(t);
      await t.pumpAndSettle();

      final personals = (await t.runAsync(
        () => db.watchPersonalDebts().first,
      ))!;
      expect(personals, hasLength(1));
      expect(personals.single.personName, 'Mehmet');
      expect(personals.single.totalAmountKurus, 250000);

      await unmountAndFlushDrift(t);
    });

    testWidgets('no overflow at 360 in light and dark', (t) async {
      await t.runAsync(seedUserCase);
      await t.runAsync(
        () => db.createPersonalDebt(
          personName: 'Ahmet',
          direction: 'i_owe',
          totalAmountKurus: 500000,
        ),
      );

      for (final theme in [buildLightTheme(), buildDarkTheme()]) {
        await pumpDebtApp(t, size: const Size(360, 844), theme: theme);
        expect(t.takeException(), isNull);
        await unmountAndFlushDrift(t);
      }
    });
  });
}
