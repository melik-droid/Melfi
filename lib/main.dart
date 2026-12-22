import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/language.dart';
import 'app/prefs.dart';
import 'data/db/database.dart';
import 'data/db/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('tr');
  await initializeDateFormatting('en');

  final db = AppDatabase(
    null,
    DateTime.now,
    resolveLocale(
      AppLanguage.system,
      WidgetsBinding.instance.platformDispatcher.locales,
    ).languageCode,
  );
  final prefs = await loadPrefs(
    () => settingsAtStart(db),
    onError: (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack, library: 'melfi'),
      );
      // The app opens without the first launch now. At the next start it could
      // come up in front of the user's records.
      unawaited(db.removeSetting(onboardingKey).catchError((Object _) {}));
    },
  );

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWith((ref) {
          ref.onDispose(db.close);
          return db;
        }),
        initialPrefsProvider.overrideWithValue(prefs),
      ],
      child: const MelfiApp(),
    ),
  );
}
