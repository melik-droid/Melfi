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
import 'package:melfi/design/tokens.dart';
import 'package:melfi/features/home/home_providers.dart';
import 'package:melfi/features/money/calendar_screen.dart';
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

  Future<void> pumpCalendarApp(
    WidgetTester t, {
    required DateTime today,
    Size size = const Size(390, 844),
    ThemeData? theme,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    final router = buildRouter(initialLocation: '/money/calendar');
    addTearDown(router.dispose);

    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          todayProvider.overrideWithValue(today),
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

  group('CalendarScreen', () {
    testWidgets('february 2027 starts on Monday column', (t) async {
      // 1 Şubat 2027 is a Monday.
      await pumpCalendarApp(t, today: DateTime(2027, 2, 10));

      expect(find.byType(CalendarScreen), findsOneWidget);
      expect(find.text('Takvim'), findsOneWidget);
      expect(find.text('Şubat 2027'), findsOneWidget);

      final mondayHeaderX = t.getCenter(find.text('Pt')).dx;
      final day1X = t.getCenter(find.byKey(const Key('calendarDay_1'))).dx;
      final day2X = t.getCenter(find.byKey(const Key('calendarDay_2'))).dx;
      final day8X = t.getCenter(find.byKey(const Key('calendarDay_8'))).dx;

      expect(day1X, closeTo(mondayHeaderX, 1.0));
      expect(day2X, greaterThan(day1X));
      expect(day8X, closeTo(day1X, 1.0));

      // Legend items are visible.
      expect(find.text('Gelir'), findsOneWidget);
      expect(find.text('Abonelik'), findsOneWidget);
      expect(find.text('Kart ödemesi'), findsOneWidget);
      expect(find.text('Kesim'), findsOneWidget);

      await unmountAndFlushDrift(t);
    });

    testWidgets('due day dot', (t) async {
      await t.runAsync(() async {
        await db.createCreditCard(
          name: 'İş Bankası',
          bankName: 'İş Bankası',
          creditLimitKurus: 31210000,
          currentDebtKurus: 4252528,
          closingDay: 10,
          dueDay: 20,
          minPaymentRate: 0.40,
          contractualMonthlyRate: 0.045,
          overdueMonthlyRate: 0.048,
        );
      });

      await pumpCalendarApp(t, today: DateTime(2026, 11, 27));

      final day20Cell = find.byKey(const Key('calendarDay_20'));
      expect(day20Cell, findsOneWidget);

      final dotFinder = find.descendant(
        of: day20Cell,
        matching: find.byWidgetPredicate((widget) {
          if (widget is! Container) return false;
          final decoration = widget.decoration;
          if (decoration is! BoxDecoration) return false;
          return decoration.shape == BoxShape.circle &&
              decoration.color == BerrakColors.light.debt;
        }),
      );
      expect(dotFinder, findsOneWidget);

      await unmountAndFlushDrift(t);
    });

    testWidgets('tap day lists marks and transactions, empty day shows empty copy', (
      t,
    ) async {
      await t.runAsync(() async {
        await db.createRecurringRule(
          title: 'Claude',
          type: 'expense',
          kind: 'subscription',
          accountId: 'acc_isbank_checking',
          amountKurus: 100000,
          dayOfMonth: 5,
        );
        await db.recordTransaction(
          accountId: 'acc_cash_try',
          type: 'expense',
          amountKurus: 25000,
          occurredAt: DateTime(2026, 11, 5, 14, 30),
          description: 'Kahve Molası',
          categoryId: 'cat_exp_dining',
        );
      });

      await pumpCalendarApp(t, today: DateTime(2026, 11, 27));

      // Today (27) has no marks or transactions.
      expect(find.text('Bu günde kayıt yok.'), findsOneWidget);
      expect(find.text('Claude'), findsNothing);

      // Tap day 5 -> lists Claude mark and Kahve Molası transaction.
      await t.tap(find.byKey(const Key('calendarDay_5')));
      await t.pumpAndSettle();

      expect(find.text('Claude'), findsOneWidget);
      expect(find.text('Kahve Molası'), findsOneWidget);
      expect(find.text('Bu günde kayıt yok.'), findsNothing);

      await unmountAndFlushDrift(t);
    });

    testWidgets('no overflow at 360 in light and dark', (t) async {
      await t.runAsync(() async {
        await db.createCreditCard(
          name: 'İş Bankası',
          bankName: 'İş Bankası',
          creditLimitKurus: 31210000,
          currentDebtKurus: 4252528,
          closingDay: 15,
          dueDay: 15,
          minPaymentRate: 0.40,
          contractualMonthlyRate: 0.045,
          overdueMonthlyRate: 0.048,
        );
        await db.createRecurringRule(
          title: 'Maaş',
          type: 'income',
          kind: 'income',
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
          dayOfMonth: 15,
        );
      });

      for (final theme in [buildLightTheme(), buildDarkTheme()]) {
        await pumpCalendarApp(
          t,
          today: DateTime(2026, 11, 15),
          size: const Size(360, 844),
          theme: theme,
        );
        expect(find.text('Maaş'), findsOneWidget);
        expect(find.text('Claude'), findsOneWidget);
        expect(t.takeException(), isNull);
        await unmountAndFlushDrift(t);
      }
    });
  });
}
