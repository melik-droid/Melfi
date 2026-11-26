import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/router.dart';
import 'package:melfi/app/theme.dart';
import 'package:melfi/core/database/database_provider.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/debts/debts_screen.dart';
import 'package:melfi/features/plan/plan_screen.dart';
import 'package:melfi/features/settings/settings_screen.dart';
import 'package:melfi/features/transactions/add_transaction_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/overrides.dart';

Future<void> pumpApp(
  WidgetTester t,
  Size size, {
  ThemeData? theme,
  String initialLocation = '/',
  List<dynamic>? extraOverrides,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);

  final router = buildRouter(initialLocation: initialLocation);
  addTearDown(router.dispose);

  final app = MaterialApp.router(
    theme: theme ?? buildLightTheme(),
    routerConfig: router,
  );

  await t.pumpWidget(
    ProviderScope(
      overrides: emptyDbOverrides,
      child: extraOverrides == null
          ? app
          : ProviderScope(overrides: extraOverrides.cast(), child: app),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('tr_TR');
  });

  testWidgets('phone width shows 5-tab bottom bar, no sidebar', (t) async {
    await pumpApp(t, const Size(390, 844));
    expect(find.byKey(const Key('bottomBar')), findsOneWidget);
    expect(find.byKey(const Key('sidebar')), findsNothing);
    for (final l in ['Özet', 'Para', 'Borç', 'Birikim', 'Plan']) {
      expect(
        find.descendant(
          of: find.byKey(const Key('bottomBar')),
          matching: find.text(l),
        ),
        findsOneWidget,
      );
    }
    expect(
      find.descendant(
        of: find.byKey(const Key('bottomBar')),
        matching: find.byIcon(PhFill.house),
      ),
      findsOneWidget,
    );
  });

  testWidgets('839 px is mobile, 840 px is web sidebar', (t) async {
    await pumpApp(t, const Size(839, 900));
    expect(find.byKey(const Key('sidebar')), findsNothing);
    expect(find.byKey(const Key('bottomBar')), findsOneWidget);

    await pumpApp(t, const Size(840, 900));
    expect(find.byKey(const Key('sidebar')), findsOneWidget);
    expect(find.byKey(const Key('bottomBar')), findsNothing);
    expect(find.text('melfi'), findsOneWidget);
    expect(find.text('Ara veya komut'), findsOneWidget);
    expect(find.byIcon(Ph.command), findsOneWidget);
    expect(find.text('Harcama gir'), findsOneWidget);
    expect(find.text('Ayarlar'), findsOneWidget);
    expect(find.text('Kısayollar'), findsOneWidget);
    expect(find.text('?'), findsOneWidget);
    for (final hint in ['G O', 'G P', 'G B', 'G İ', 'G L']) {
      expect(find.text(hint), findsOneWidget);
    }
  });

  testWidgets('tapping Borç goes to /debt; settings is outside the shell', (
    t,
  ) async {
    await pumpApp(t, const Size(390, 844));
    await t.tap(
      find.descendant(
        of: find.byKey(const Key('bottomBar')),
        matching: find.text('Borç'),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(DebtsScreen), findsOneWidget);

    await t.tap(
      find.descendant(
        of: find.byKey(const Key('bottomBar')),
        matching: find.text('Plan'),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(PlanScreen), findsOneWidget);
    expect(find.text("Plan sekmesi Plan 5'te geliyor."), findsOneWidget);

    await t.tap(
      find.descendant(
        of: find.byKey(const Key('bottomBar')),
        matching: find.text('Özet'),
      ),
    );
    await t.pumpAndSettle();

    // Use a wider mobile viewport (< 840) so legacy SettingsScreen headers fit
    // under the square Ahem test font while verifying /settings is outside shell.
    t.view.physicalSize = const Size(760, 844);
    await t.pumpAndSettle();

    await t.tap(find.byIcon(Ph.userCircle));
    await t.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.byKey(const Key('bottomBar')), findsNothing);
  });

  testWidgets('wide sidebar shows pending sync badge and pushes /settings', (
    t,
  ) async {
    await pumpApp(
      t,
      const Size(1024, 900),
      extraOverrides: [
        pendingSyncCountProvider.overrideWith((ref) => Stream.value(4)),
      ],
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('sidebar')),
        matching: find.text('4'),
      ),
      findsOneWidget,
    );

    await t.tap(
      find.descendant(
        of: find.byKey(const Key('sidebar')),
        matching: find.text('Ayarlar'),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.byKey(const Key('sidebar')), findsNothing);
  });

  testWidgets('wide sidebar Harcama gir opens AddTransactionSheet', (t) async {
    await pumpApp(t, const Size(1024, 900));
    await t.tap(find.text('Harcama gir'));
    await t.pumpAndSettle();
    expect(find.byType(AddTransactionSheet), findsOneWidget);
  });

  testWidgets('dark theme applies Berrak dark tokens to shell', (t) async {
    await pumpApp(t, const Size(1024, 900), theme: buildDarkTheme());
    final sidebar = t.widget<Container>(
      find
          .descendant(
            of: find.byKey(const Key('sidebar')),
            matching: find.byType(Container),
          )
          .first,
    );
    expect((sidebar.decoration as BoxDecoration).color, BerrakColors.dark.bg);
  });
}
