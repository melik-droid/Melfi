import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/theme.dart';
import 'package:melfi/core/database/app_database.dart';
import 'package:melfi/core/financial_engine/cash_flow_engine.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/home/home_providers.dart';
import 'package:melfi/features/home/home_screen.dart';
import 'package:melfi/features/plan/plan_screen.dart';
import 'package:melfi/features/transactions/transactions_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/overrides.dart';
import '../../support/pump_app.dart';

void main() {
  final today = DateTime(2026, 11, 27);
  final stamp = DateTime(2026, 11, 1);

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('tr_TR');
  });

  RecurringRule rule({
    required String id,
    required String title,
    required String type,
    required int amountKurus,
    int dayOfMonth = 15,
  }) {
    return RecurringRule(
      id: id,
      title: title,
      type: type,
      kind: type == 'income' ? 'income' : 'bill',
      accountId: 'acc_checking',
      amountKurus: amountKurus,
      dayOfMonth: dayOfMonth,
      isFixed: true,
      isActive: true,
      updatedAt: stamp,
    );
  }

  (Account, CreditCardProfile) isBankCard() {
    final account = Account(
      id: 'card_is',
      name: 'İş Bankası',
      type: 'credit_card',
      bankName: 'İş Bankası',
      currency: 'TRY',
      balanceKurus: -4252528,
      colorHex: 0xFF1E3A8A,
      isArchived: false,
      createdAt: stamp,
      updatedAt: stamp,
    );
    final profile = CreditCardProfile(
      accountId: 'card_is',
      creditLimitKurus: 31210000,
      closingDay: 10,
      dueDay: 20,
      minPaymentRate: 0.40,
      contractualMonthlyRate: 0.045,
      overdueMonthlyRate: 0.048,
      kkdfRate: 0.15,
      bsmvRate: 0.15,
      updatedAt: stamp,
    );
    return (account, profile);
  }

  CashFlowInputs userCaseInputs() {
    return CashFlowInputs(
      today: today,
      rules: [
        rule(id: 'r_inc', title: 'Maaş', type: 'income', amountKurus: 1200000),
        rule(
          id: 'r_claude',
          title: 'Claude',
          type: 'expense',
          amountKurus: 100000,
          dayOfMonth: 28,
        ),
        rule(
          id: 'r_hbo',
          title: 'HBO Max',
          type: 'expense',
          amountKurus: 11500,
          dayOfMonth: 29,
        ),
      ],
      cards: [isBankCard()],
    );
  }

  testWidgets('shows the user case free amount in debt colour', (t) async {
    final inputs = userCaseInputs();
    await pumpApp(
      t,
      const Size(390, 844),
      extraOverrides: [
        todayProvider.overrideWithValue(today),
        cashFlowInputsProvider.overrideWithValue(AsyncData(inputs)),
      ],
    );

    final amountFinder = find.text('-₺6.125,11');
    expect(amountFinder, findsOneWidget);
    final amountText = t.widget<Text>(amountFinder);
    expect(amountText.style?.color, BerrakColors.light.debt);
    expect(find.text('tahmini'), findsNothing);

    // Overdue card todo shows subtitle.
    expect(find.text('İş Bankası asgari ödemesi'), findsOneWidget);
    expect(find.text('Son ödeme günü geçti'), findsOneWidget);

    // Upcoming payments show with DateCell.
    expect(find.text('Claude'), findsOneWidget);
    expect(find.text('28'), findsOneWidget);
    expect(find.text('Kas'), findsWidgets);
  });

  testWidgets('estimate chip shows without income', (t) async {
    final inputs = CashFlowInputs(today: today);
    await pumpApp(
      t,
      const Size(390, 844),
      extraOverrides: [
        todayProvider.overrideWithValue(today),
        cashFlowInputsProvider.overrideWithValue(AsyncData(inputs)),
      ],
    );

    expect(find.text('tahmini'), findsOneWidget);
    expect(find.text('Önümüzdeki 14 günde ödeme yok.'), findsOneWidget);
  });

  testWidgets('tapping free amount opens breakdown', (t) async {
    final inputs = userCaseInputs();
    await pumpApp(
      t,
      const Size(390, 844),
      extraOverrides: [
        todayProvider.overrideWithValue(today),
        cashFlowInputsProvider.overrideWithValue(AsyncData(inputs)),
      ],
    );

    await t.tap(find.byKey(const Key('freeAmount')));
    await t.pumpAndSettle();

    expect(find.text('Gelir'), findsOneWidget);
    expect(find.text('Faturalar ve abonelikler'), findsOneWidget);
    expect(find.text('Taksitler'), findsOneWidget);
    expect(find.text('Krediler'), findsOneWidget);
    expect(find.text('Kart asgari ödemeleri'), findsOneWidget);
    expect(find.text('Harcanan'), findsOneWidget);
    expect(find.text('Serbest'), findsOneWidget);
  });

  testWidgets('add button calls onAddExpense', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    var tapped = 0;
    final inputs = CashFlowInputs(today: today);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...emptyDbOverrides,
          todayProvider.overrideWithValue(today),
          cashFlowInputsProvider.overrideWithValue(AsyncData(inputs)),
        ],
        child: MaterialApp(
          theme: buildLightTheme(),
          home: HomeScreen(onAddExpense: () => tapped++),
        ),
      ),
    );
    await t.pumpAndSettle();

    await t.tap(find.byKey(const Key('addExpenseButton')));
    await t.pumpAndSettle();
    expect(tapped, 1);
  });

  testWidgets('todo tap navigates to /money', (t) async {
    final inputs = CashFlowInputs(today: today);
    await pumpApp(
      t,
      const Size(390, 844),
      extraOverrides: [
        todayProvider.overrideWithValue(today),
        cashFlowInputsProvider.overrideWithValue(AsyncData(inputs)),
      ],
    );

    await t.tap(find.text('Gelirini ekle'));
    await t.pumpAndSettle();

    expect(find.byType(TransactionsScreen), findsOneWidget);
    expect(find.text('Gelir, Gider & Bütçe'), findsOneWidget);

    // Flush Drift's zero-duration stream cleanup timer scheduled when
    // TransactionsScreen's StreamBuilder unmounts.
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(milliseconds: 1));
  });

  testWidgets('month picker steps forward to Aralık 2026', (t) async {
    final inputs = CashFlowInputs(today: today);
    await pumpApp(
      t,
      const Size(390, 844),
      extraOverrides: [
        todayProvider.overrideWithValue(today),
        cashFlowInputsProvider.overrideWithValue(AsyncData(inputs)),
      ],
    );

    expect(find.text('Kasım 2026'), findsOneWidget);

    await t.tap(
      find.descendant(
        of: find.byKey(const Key('monthPicker')),
        matching: find.byIcon(Ph.caretRight),
      ),
    );
    await t.pumpAndSettle();

    expect(find.text('Aralık 2026'), findsOneWidget);
  });

  testWidgets('tapping projection chart navigates to /plan', (t) async {
    final inputs = CashFlowInputs(
      today: today,
      rules: [
        rule(id: 'r_inc', title: 'Maaş', type: 'income', amountKurus: 5000000),
      ],
    );
    await pumpApp(
      t,
      const Size(390, 844),
      extraOverrides: [
        todayProvider.overrideWithValue(today),
        cashFlowInputsProvider.overrideWithValue(AsyncData(inputs)),
      ],
    );

    expect(find.text('Bu ay yapılacak bir şey yok.'), findsOneWidget);

    await t.scrollUntilVisible(
      find.byKey(const Key('projectionChart')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.byKey(const Key('projectionChart')));
    await t.pumpAndSettle();

    expect(find.byType(PlanScreen), findsOneWidget);
  });

  testWidgets('no overflow at 360 with text scale 1.3 in light and dark', (
    t,
  ) async {
    final inputs = CashFlowInputs(
      today: today,
      rules: [
        rule(
          id: 'r_big',
          title: 'Maaş',
          type: 'income',
          amountKurus: 123456789,
        ),
        rule(
          id: 'r_claude',
          title: 'Claude',
          type: 'expense',
          amountKurus: 0,
          dayOfMonth: 28,
        ),
      ],
    );

    for (final theme in [buildLightTheme(), buildDarkTheme()]) {
      await pumpApp(
        t,
        const Size(360, 844),
        theme: theme,
        textScaler: const TextScaler.linear(1.3),
        extraOverrides: [
          todayProvider.overrideWithValue(today),
          cashFlowInputsProvider.overrideWithValue(AsyncData(inputs)),
        ],
      );
      expect(find.text('₺1.234.567,89'), findsOneWidget);
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('wide layout puts upcoming beside free amount', (t) async {
    final inputs = userCaseInputs();
    await pumpApp(
      t,
      const Size(1440, 900),
      extraOverrides: [
        todayProvider.overrideWithValue(today),
        cashFlowInputsProvider.overrideWithValue(AsyncData(inputs)),
      ],
    );

    final freeRect = t.getRect(find.byKey(const Key('freeAmount')));
    final upcomingRect = t.getRect(find.byKey(const Key('upcomingList')));
    expect(upcomingRect.left, greaterThan(freeRect.right));

    final amountText = t.widget<Text>(find.text('-₺6.125,11'));
    expect(amountText.style?.fontSize, 52);
    expect(find.byKey(const Key('projectionChart')), findsOneWidget);
    expect(find.byKey(const Key('todoList')), findsOneWidget);
  });

  testWidgets('wide has no in-page add button', (t) async {
    final inputs = userCaseInputs();
    await pumpApp(
      t,
      const Size(1440, 900),
      extraOverrides: [
        todayProvider.overrideWithValue(today),
        cashFlowInputsProvider.overrideWithValue(AsyncData(inputs)),
      ],
    );

    expect(find.byKey(const Key('addExpenseButton')), findsNothing);
  });

  testWidgets('wide breakdown is a dialog', (t) async {
    final inputs = userCaseInputs();
    await pumpApp(
      t,
      const Size(1440, 900),
      extraOverrides: [
        todayProvider.overrideWithValue(today),
        cashFlowInputsProvider.overrideWithValue(AsyncData(inputs)),
      ],
    );

    await t.tap(find.byKey(const Key('freeAmount')));
    await t.pump();

    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Kart asgari ödemeleri').hitTestable(), findsOneWidget);
  });
}
