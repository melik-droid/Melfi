import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/theme.dart';
import 'package:melfi/core/constants/tr_finance_defaults.dart';
import 'package:melfi/core/database/app_database.dart';
import 'package:melfi/core/database/database_provider.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/debt/card_form.dart';
import 'package:melfi/features/home/home_providers.dart';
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

  Future<void> pumpFormHost(
    WidgetTester t, {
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
          todayProvider.overrideWithValue(fixedToday),
        ],
        child: MaterialApp(
          theme: theme ?? buildLightTheme(),
          home: Scaffold(
            body: Center(
              child: Builder(
                builder: (context) => FilledButton(
                  key: const Key('openCardForm'),
                  onPressed: () => showCardForm(context),
                  child: const Text('Kart ekle'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(t);
  }

  group('CardForm', () {
    testWidgets('form preview updates live', (t) async {
      await pumpFormHost(t);

      await t.tap(find.byKey(const Key('openCardForm')));
      await t.pumpAndSettle();
      await settle(t);

      await t.enterText(find.byKey(const Key('cardBankField')), 'İş Bankası');
      await t.pump();
      await t.enterText(find.byKey(const Key('cardNameField')), 'Maximum');
      await t.pump();
      await t.enterText(find.byKey(const Key('cardLast4Field')), '4821');
      await t.pump();

      expect(
        find.descendant(
          of: find.byType(CardFace),
          matching: find.text('•••• 4821'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(CardFace),
          matching: find.text('İş Bankası'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(CardFace),
          matching: find.text('Maximum'),
        ),
        findsOneWidget,
      );

      final swatch = find.byKey(const Key('cardColor_0xFFB4232B'));
      await t.ensureVisible(swatch);
      await t.pump();
      await t.tap(swatch);
      await t.pump();

      final face = t.widget<CardFace>(find.byType(CardFace));
      expect(face.color, const Color(0xFFB4232B));

      await unmountAndFlushDrift(t);
    });

    testWidgets('form saves card with last4 and default TR rates', (t) async {
      await pumpFormHost(t);

      await t.tap(find.byKey(const Key('openCardForm')));
      await t.pumpAndSettle();
      await settle(t);

      await t.enterText(find.byKey(const Key('cardBankField')), 'İş Bankası');
      await t.enterText(find.byKey(const Key('cardNameField')), 'Maximum');
      await t.enterText(find.byKey(const Key('cardLast4Field')), '4821');
      await t.pump();

      final swatch = find.byKey(const Key('cardColor_0xFF0E0E12'));
      await t.ensureVisible(swatch);
      await t.pump();
      await t.tap(swatch);
      await t.pump();

      final limitField = find.byKey(const Key('cardLimitField'));
      await t.ensureVisible(limitField);
      await t.pump();
      await t.enterText(limitField, '312100');

      final debtField = find.byKey(const Key('cardDebtField'));
      await t.ensureVisible(debtField);
      await t.pump();
      await t.enterText(debtField, '42525,28');

      final closingField = find.byKey(const Key('cardClosingDayField'));
      await t.ensureVisible(closingField);
      await t.pump();
      await t.enterText(closingField, '10');

      final dueField = find.byKey(const Key('cardDueDayField'));
      await t.ensureVisible(dueField);
      await t.pump();
      await t.enterText(dueField, '20');
      await t.pump();

      final saveBtn = find.byKey(const Key('saveCard'));
      await t.ensureVisible(saveBtn);
      await t.pump();
      await t.tap(saveBtn);
      await settle(t);
      await t.pumpAndSettle();

      final cards = (await t.runAsync(() => db.watchCreditCards().first))!;
      expect(cards, hasLength(1));
      final (account, profile) = cards.single;
      expect(account.bankName, 'İş Bankası');
      expect(account.name, 'Maximum');
      expect(account.colorHex, 0xFF0E0E12);
      expect(account.balanceKurus, -4252528);
      expect(profile.creditLimitKurus, 31210000);
      expect(profile.last4, '4821');
      expect(profile.closingDay, 10);
      expect(profile.dueDay, 20);
      expect(profile.minPaymentRate, 0.40);
      expect(
        profile.contractualMonthlyRate,
        TrFinanceDefaults.creditCardContractualMonthlyRate,
      );
      expect(
        profile.overdueMonthlyRate,
        TrFinanceDefaults.creditCardOverdueMonthlyRate,
      );

      await unmountAndFlushDrift(t);
    });

    testWidgets('showCardForm uses dialog on wide and sheet on narrow', (
      t,
    ) async {
      await pumpFormHost(t, size: const Size(1440, 900));
      await t.tap(find.byKey(const Key('openCardForm')));
      await t.pump();
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.byType(CardForm), findsOneWidget);
      await unmountAndFlushDrift(t);

      await pumpFormHost(t, size: const Size(390, 844));
      await t.tap(find.byKey(const Key('openCardForm')));
      await t.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.byType(CardForm), findsOneWidget);
      await unmountAndFlushDrift(t);
    });

    testWidgets('no overflow at 360 in light and dark', (t) async {
      for (final theme in [buildLightTheme(), buildDarkTheme()]) {
        await pumpFormHost(t, theme: theme, size: const Size(360, 844));
        await t.tap(find.byKey(const Key('openCardForm')));
        await t.pumpAndSettle();
        await settle(t);

        expect(find.byType(CardFace), findsOneWidget);
        expect(find.byType(CardForm), findsOneWidget);
        expect(t.takeException(), isNull);

        await unmountAndFlushDrift(t);
      }
    });
  });
}
