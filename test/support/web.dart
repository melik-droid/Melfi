import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/app.dart';
import 'package:melfi/app/platform.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/app/router.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/features/wallet/wallet_model.dart';

import 'db.dart';
import 'ledger.dart';
import 'wallet.dart';

/// The whole app as the web shows it: wide layout allowed, shortcuts on.
Future<AppDatabase> pumpWebApp(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  String location = '/',
  double textScale = 1,
  AppPrefs prefs = const AppPrefs(),
  Wallet? wallet,
  FakeMoves? moves,
  FakeRecurring? recurring,
  FakeCategories? categories,
  bool phone = false,
  List<Override> overrides = const [],
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  final db = testDb();
  await t.runAsync(db.readSettings);
  final router = buildRouter(initialLocation: location);
  addTearDown(router.dispose);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        phoneProvider.overrideWithValue(phone),
        ...ledgerOverrides(
          prefs: prefs,
          wallet: wallet ?? testWallet(),
          moves: moves,
          recurring: recurring,
          categories: categories,
        ),
        ...overrides,
      ],
      child: MelfiApp(router: router),
    ),
  );
  await t.pumpAndSettle();
  return db;
}
